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
    private var sessionCredential: MRTDCredential?
    private var isSampleDocumentSession = false
    private var isImportSession = false
    private var documentPickerHandler: DocumentPickerHandler?

    init(nav: UINavigationController) { self.nav = nav }

    func startPassportFlow() {
        // The welcome screen is shown at the start of every scan, not just the first.
        showWelcome()
    }

    private func showWelcome() {
        let vc = WelcomeViewController()
        vc.onGetStarted = { [weak self] in
            // Flag already set inside WelcomeViewController before this fires.
            self?.showDocumentTypePicker()
        }
        nav.pushViewController(vc, animated: true)
    }

    private func showDocumentTypePicker() {
        let vc = DocumentTypeViewController()
        vc.onScanMRZ = { [weak self] in self?.startCameraFlow() }
        vc.onEnterCAN = { [weak self] in self?.showCANEntry() }
        nav.pushViewController(vc, animated: true)
    }

    private func showCANEntry() {
        let vc = CANEntryViewController()
        vc.onCANEntered = { [weak self] can in self?.showNFC(.can(can)) }
        nav.pushViewController(vc, animated: true)
    }

    private func showCameraPermissionPrimer() {
        let vc = CameraPermissionPrimerViewController()
        vc.onGranted = { [weak self] in self?.startCameraFlow() }
        vc.onDenied  = { [weak self] in self?.presentCameraAccessAlert() }
        nav.pushViewController(vc, animated: true)
    }

    private func startCameraFlow() {
        // Camera preflight
        let status = CapabilityChecker.cameraStatus()
        if status == .denied || status == .restricted || !CapabilityChecker.cameraAvailable() {
            presentCameraAccessAlert()
            return
        }
        if status == .notDetermined {
            // Show primer screen before triggering the native permission dialog.
            showCameraPermissionPrimer()
            return
        }

        // NFC unavailable is non-blocking — the NFC screen handles it inline.

        let scan = MRZScanViewController(ocrService: ocr)
        scan.title = "Scan the Data Strip"
        scan.onMRZCaptured = { [weak self] mrz in
            guard let s = mrz.mrzString else { return } // non-nil when valid

            if SampleDocumentTrigger.matches(s) {
                self?.showSampleDocument(source: "mrz_ocr")
                return
            }

            self?.showNFC(.mrz(s))
        }

        nav.pushViewController(scan, animated: true)
    }

    #if DEBUG
    /// Debug builds only: opens gmrtd's sample document directly, for development and
    /// screenshots in the Simulator, which has no camera to scan the sample MRZ.
    /// Launch with the `-ShowSampleDocument` argument (see README).
    func showSampleDocumentForDevelopment() {
        showSampleDocument(source: "launch_argument")
    }
    #endif

    private func showSampleDocument(source: String) {
        sessionCredential = .mrz(SampleDocumentTrigger.mrz)
        isSampleDocumentSession = true
        AppAnalytics.log("sample_document_triggered", ["source": source])

        DispatchQueue.global().async { [weak self] in
            guard let self else { return }
            do {
                let result = try SampleDocument.load()
                DispatchQueue.main.async {
                    self.showDocument(ChipData(cborData: result.cborData, summary: result.summary, aaChallenge: result.aaChallenge, isSample: true))
                }
            } catch {
                DispatchQueue.main.async {
                    self.presentAlert(title: "Sample Document Unavailable",
                                      message: error.localizedDescription)
                }
            }
        }
    }

    private func showNFC(_ credential: MRTDCredential) {
        sessionCredential = credential
        isSampleDocumentSession = false
        let vc = NFCReadViewController(nfcService: nfc, credential: credential)
        vc.title = "Scan the Chip"
        vc.onReadComplete = { [weak self] chip in self?.showDocument(chip) }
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
        isImportSession = true
        isSampleDocumentSession = false
        sessionCredential = nil
        AppAnalytics.log("document_import_triggered", ["source": "file"])

        let data: Data
        do {
            data = try Self.readSecurityScoped(url)
        } catch {
            TemporaryFiles.removeImportedCopy(url)
            presentAlert(title: "Couldn't Import Document", message: errorMessage(for: error))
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
                    self.showDocument(chip)
                case let .failure(error):
                    self.presentAlert(title: "Couldn't Import Document",
                                       message: self.errorMessage(for: .verification(error)))
                }
            }
        }
    }

    /// `LSSupportsOpeningDocumentsInPlace` means incoming URLs may point at the file's
    /// original location (e.g. iCloud Drive) rather than an auto-copied sandbox file, so
    /// reads must be security-scoped and coordinated rather than a plain `Data(contentsOf:)`.
    private static func readSecurityScoped(_ url: URL) throws -> Data {
        let accessedScope = url.startAccessingSecurityScopedResource()
        defer { if accessedScope { url.stopAccessingSecurityScopedResource() } }

        var coordinatorError: NSError?
        var result: Result<Data, Error>?
        NSFileCoordinator().coordinate(readingItemAt: url, error: &coordinatorError) { coordinatedURL in
            result = Result {
                // gmrtd rejects documents over 8 MiB anyway; check before loading a large file into memory.
                if let size = try? coordinatedURL.resourceValues(forKeys: [.fileSizeKey]).fileSize,
                   size > maxImportFileSize {
                    throw ImportFileTooLarge()
                }
                return try Data(contentsOf: coordinatedURL)
            }
        }
        if let coordinatorError { throw coordinatorError }
        return try result!.get()
    }

    private static let maxImportFileSize = 8 * 1024 * 1024
    private struct ImportFileTooLarge: Error {}

    private func errorMessage(for readError: Error) -> String {
        if readError is ImportFileTooLarge {
            return "This file is too large to be an exported document."
        }
        return errorMessage(for: .unreadableFile(readError))
    }

    private enum DocumentImportError {
        case unreadableFile(Error)
        case verification(DocumentJsonRegenerationError)
    }

    private func errorMessage(for error: DocumentImportError) -> String {
        switch error {
        case let .unreadableFile(underlying):
            return "Couldn't read the selected file. \(underlying.localizedDescription)"
        case .verification(.missingCbor):
            return "This file doesn't contain a verifiable document."
        case .verification(.verifierUnavailable):
            return "This document could not be verified."
        case let .verification(.verificationFailed(underlying)):
            return "This document could not be verified. \(underlying.localizedDescription)"
        case .verification(.invalidUtf8):
            return "This file doesn't look like a valid Inspekt.ID document."
        case .verification(.summaryDecodingFailed):
            return "This document could not be verified."
        }
    }

    func showSettings() {
        let vc = SettingsViewController()
        nav.pushViewController(vc, animated: true)
    }

    private func logDocumentScanSessionCompleted(chip: ChipData) {
        var params: [String: Any] = [
            "has_verifiable_document": chip.cborData != nil ? "true" : "false",
            "is_sample": chip.isSample ? "true" : "false",
        ]
        if isSampleDocumentSession {
            params["auth_method"] = "sample"
        } else if isImportSession {
            params["auth_method"] = "import"
        } else {
            switch sessionCredential {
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

    private func showDocument(_ chip: ChipData) {
        logDocumentScanSessionCompleted(chip: chip)
        let item = ScanHistoryItem.make(from: chip)
        ScanHistoryStore.shared.append(item)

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
