//
//  AppCoordinator.swift
//  InspektID
//
//  Created by Oscar Sanderson on 8/9/25.
//

import UIKit
import UniformTypeIdentifiers
import AVFoundation

import GmrtdKit

final class AppCoordinator {
    let nav: UINavigationController
    private let ocr = VisionMRZOCRService()
    private let nfc = MRTDReader()
    private let historyStore: ScanHistoryStore
    private let cameraStatus: () -> AVAuthorizationStatus
    private let cameraAvailable: () -> Bool
    private var isLoadingSample = false
    private var documentPickerHandler: DocumentPickerHandler?

    init(nav: UINavigationController, historyStore: ScanHistoryStore = .shared,
         cameraStatus: @escaping () -> AVAuthorizationStatus = CapabilityChecker.cameraStatus,
         cameraAvailable: @escaping () -> Bool = CapabilityChecker.cameraAvailable) {
        self.nav = nav
        self.historyStore = historyStore
        self.cameraStatus = cameraStatus
        self.cameraAvailable = cameraAvailable
    }

    func startPassportFlow() {
        let vc = WelcomeViewController()
        vc.onStartScan = { [weak self] saveToHistory in
            self?.showDocumentTypePicker(saveToHistory: saveToHistory)
        }
        nav.pushViewController(vc, animated: true)
    }

    private func showDocumentTypePicker(saveToHistory: Bool) {
        let vc = DocumentTypeViewController()
        vc.onScanMRZ = { [weak self] in self?.startCameraFlow(saveToHistory: saveToHistory) }
        vc.onEnterCAN = { [weak self] in self?.showCANEntry(saveToHistory: saveToHistory) }
        nav.pushViewController(vc, animated: true)
    }

    private func showCANEntry(saveToHistory: Bool) {
        let vc = CANEntryViewController()
        vc.onCANEntered = { [weak self] can in self?.showNFC(.can(can), saveToHistory: saveToHistory) }
        nav.pushViewController(vc, animated: true)
    }

    private func showCameraPermissionPrimer(saveToHistory: Bool) {
        let vc = CameraPermissionPrimerViewController()
        vc.onGranted = { [weak self] in self?.startCameraFlow(saveToHistory: saveToHistory) }
        vc.onDenied  = { [weak self] in self?.presentCameraAccessAlert() }
        nav.pushViewController(vc, animated: true)
    }

    private func startCameraFlow(saveToHistory: Bool) {
        // Camera preflight
        let status = cameraStatus()
        if status == .denied || status == .restricted || !cameraAvailable() {
            presentCameraAccessAlert()
            return
        }
        if status == .notDetermined {
            // Show primer screen before triggering the native permission dialog.
            showCameraPermissionPrimer(saveToHistory: saveToHistory)
            return
        }

        // NFC unavailable is non-blocking — the NFC screen handles it inline.

        let scan = MRZScanViewController(ocrService: ocr)
        scan.title = "Scan the Data Strip"
        scan.onMRZCaptured = { [weak self, weak scan] mrz in
            guard let self, let scan, self.nav.viewControllers.last === scan,
                  let mrzString = mrz.mrzString else { return }

            if SampleDocumentTrigger.matches(mrzString) {
                self.showSampleDocument(source: "mrz_ocr", saveToHistory: saveToHistory)
                return
            }

            self.showNFC(.mrz(mrzString), saveToHistory: saveToHistory)
        }

        nav.pushViewController(scan, animated: true)
    }

    func showSampleDocument(source: String, saveToHistory: Bool) {
        guard !isLoadingSample, let presenter = nav.viewControllers.last else { return }
        isLoadingSample = true
        AppAnalytics.log("sample_document_triggered", ["source": source])

        DispatchQueue.global().async {
            let result = Result { try SampleDocument.load() }
            DispatchQueue.main.async { [weak self, weak presenter] in
                guard let self else { return }
                self.isLoadingSample = false
                guard let presenter, self.nav.viewControllers.last === presenter else { return }
                switch result {
                case .success(let sample):
                    let chip = ChipData(cborData: sample.cborData, summary: sample.summary,
                                        aaChallenge: sample.aaChallenge, isSample: true)
                    self.showDocument(chip, saveToHistory: saveToHistory)
                case .failure(let error):
                    self.presentAlert(title: "Sample Document Unavailable", message: error.localizedDescription)
                }
            }
        }
    }

    private func showNFC(_ credential: MRTDCredential, saveToHistory: Bool) {
        let vc = NFCReadViewController(nfcService: nfc, credential: credential)
        vc.title = "Scan the Chip"
        vc.onReadComplete = { [weak self, weak vc] chip in
            guard let self, let vc, self.nav.viewControllers.last === vc else { return }
            self.showDocument(chip, saveToHistory: saveToHistory, credential: credential)
        }
        vc.onScanMRZ = { [weak self] in self?.startCameraFlow(saveToHistory: saveToHistory) }
        vc.onEnterCAN = { [weak self] in self?.showCANEntry(saveToHistory: saveToHistory) }
        vc.onCancel = { [weak self] in self?.nav.popViewController(animated: true) }

        // NB we pop the previous views first
        nav.popToRootViewController(animated: false)

        nav.pushViewController(vc, animated: true)
    }

    func showHistory() {
        let vc = HistoryViewController()
        vc.onImportTapped = { [weak self, weak vc] in self?.presentDocumentPicker(from: vc) }
        nav.pushViewController(vc, animated: true)
    }

    // MARK: - Import

    /// Entry point for "Open in Inspekt.ID" (Files/AirDrop/Share Sheet). Unlike the in-app
    /// document picker, the user hasn't taken any explicit in-app action yet here, so we
    /// confirm before parsing the file and adding it to history.
    func confirmImportDocument(from url: URL) {
        let ac = UIAlertController(
            title: "Import Document?",
            message: "\u{201c}\(url.lastPathComponent)\u{201d} will be added to your scan history.",
            preferredStyle: .alert
        )
        ac.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in
            TemporaryFiles.removeImportedCopy(url)
        })
        ac.addAction(UIAlertAction(title: "Import", style: .default) { [weak self] _ in
            self?.importDocument(from: url)
        })
        nav.topViewController?.present(ac, animated: true)
    }

    private func presentDocumentPicker(from presenter: UIViewController?) {
        // Matches the exported type in Info.plist: "<bundle ID>.gmrtd-document".
        let contentType = UTType(exportedAs: "\(Bundle.main.bundleIdentifier ?? "id.inspekt.ios").gmrtd-document")
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [contentType], asCopy: true)
        let handler = DocumentPickerHandler { [weak self] url in
            self?.documentPickerHandler = nil
            self?.importDocument(from: url)
        }
        documentPickerHandler = handler
        picker.delegate = handler
        (presenter ?? nav.topViewController)?.present(picker, animated: true)
    }

    /// Imports a previously exported `.gmrtd` file (see `PassportViewController.shareTapped`) —
    /// its bytes are the document's raw CBOR, so they become `ChipData.cborData` unmodified.
    /// There's no live AA challenge for an imported file (no NFC session happened), so
    /// `regenerate` is called with `aaChallenge: nil` — same state as history items saved
    /// before AA-challenge binding existed.
    func importDocument(from url: URL) {
        AppAnalytics.log("document_import_triggered", ["source": "file"])

        let data: Data
        do {
            data = try DocumentImport.readFile(at: url)
        } catch {
            TemporaryFiles.removeImportedCopy(url)
            presentAlert(title: "Couldn't Import Document", message: DocumentImport.message(forReadError: error))
            return
        }
        // The bytes are in memory now; don't leave iOS's copy of the file behind.
        TemporaryFiles.removeImportedCopy(url)

        DispatchQueue.global().async { [weak self] in
            // An imported file came from elsewhere, so it's never a trusted source.
            let result = DocumentJsonRegenerator.regenerate(fromCbor: data, aaChallenge: nil, trustedSource: false)
            DispatchQueue.main.async {
                guard let self else { return }
                switch result {
                case let .success(regenerated):
                    let chip = ChipData(cborData: data,
                                         summary: regenerated.summary,
                                         aaChallenge: nil,
                                         isSample: false,
                                         isImported: true)
                    self.showDocument(chip, saveToHistory: true)
                case let .failure(error):
                    self.presentAlert(title: "Couldn't Import Document",
                                       message: DocumentImport.message(for: .verification(error)))
                }
            }
        }
    }

    func showSettings() {
        let vc = SettingsViewController()
        nav.pushViewController(vc, animated: true)
    }

    private func logDocumentScanSessionCompleted(chip: ChipData, credential: MRTDCredential?) {
        var params: [String: Any] = [
            "has_verifiable_document": chip.cborData != nil ? "true" : "false",
            "is_sample": chip.isSample ? "true" : "false",
        ]
        if chip.isSample {
            params["auth_method"] = "sample"
        } else if chip.isImported {
            params["auth_method"] = "import"
        } else {
            switch credential {
            case .mrz(let mrzString):
                params["auth_method"] = "mrz"
                let fmt: String
                switch mrzString.count {
                case 88: fmt = "td3"
                case 90: fmt = "td1"
                case 72: fmt = "td2"
                default: fmt = "unknown"
                }
                params["mrz_format"] = fmt
            case .can:
                params["auth_method"] = "can"
            case .mrzi:
                params["auth_method"] = "mrzi"
            case nil:
                break
            }
        }

        // Sourced from the verified chip data (not the pre-read OCR string) so it's
        // populated consistently for both the MRZ and CAN auth paths.
        let summary = chip.summary
        let attrs = summary?.identityAttributes
        if let documentCode = attrs?.documentCode {
            params["document_code"] = documentCode
        }
        let issuingState = attrs?.issuingState?.alpha3 ?? attrs?.issuingState?.name
        if let issuingState {
            params["issuing_state"] = issuingState
        }
        if let dataTrusted = summary?.dataTrusted {
            params["data_verified"] = dataTrusted ? "true" : "false"
        }
        if let chipAuthenticity = summary?.chipAuthenticity {
            params["chip_authenticity"] = Self.chipAuthenticityLabel(chipAuthenticity)
        }

        AppAnalytics.log("document_scan_session_completed", params)
    }

    // Mirrors the status values shown in Icao9303Viewer's chipAuthExplanation(_:).
    private static func chipAuthenticityLabel(_ status: ChipAuthStatus) -> String {
        switch status {
        case .none: return "none"
        case .paceCam: return "pace_cam"
        case .chipAuthentication: return "ca"
        case .activeAuthentication: return "aa"
        case .other: return "unknown"
        }
    }

    private func showDocument(_ chip: ChipData, saveToHistory: Bool, credential: MRTDCredential? = nil) {
        logDocumentScanSessionCompleted(chip: chip, credential: credential)
        let item = ScanHistoryItem.make(from: chip)
        if saveToHistory {
            historyStore.append(item)
        }

        // NB we pop the previous views first
        nav.popToRootViewController(animated: false)

        let vc = PassportViewController.display(chipData: chip)
        vc.title = item.displayName
        nav.pushViewController(vc, animated: true)
    }

    private func presentCameraAccessAlert() {
        let ac = UIAlertController(
            title: "Camera access is off",
            message: "Camera access is needed to scan the data strip.",
            preferredStyle: .alert
        )
        ac.addAction(UIAlertAction(title: "Open Settings", style: .default) { _ in
            guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
            UIApplication.shared.open(url)
        })
        ac.addAction(UIAlertAction(title: "Not Now", style: .cancel))
        nav.topViewController?.present(ac, animated: true)
    }

    private func presentAlert(title: String, message: String) {
        let ac = UIAlertController(title: title, message: message, preferredStyle: .alert)
        ac.addAction(UIAlertAction(title: "OK", style: .default))
        nav.topViewController?.present(ac, animated: true)
    }
}

private extension UINavigationController {
    var topViewController: UIViewController? {
        var vc = visibleViewController
        while let p = vc?.presentedViewController { vc = p }
        return vc ?? viewControllers.last
    }
}

/// Thin `UIDocumentPickerDelegate` adapter so `AppCoordinator` itself doesn't need to
/// inherit from `NSObject`.
private final class DocumentPickerHandler: NSObject, UIDocumentPickerDelegate {
    private let onPick: (URL) -> Void

    init(onPick: @escaping (URL) -> Void) {
        self.onPick = onPick
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard let url = urls.first else { return }
        onPick(url)
    }
}
