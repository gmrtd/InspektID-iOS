import AVFoundation
import GmrtdKit
import Testing
import UIKit
@testable import InspektID

@MainActor
struct ScanFlowTests {
    @Test func lostContactDuringUnlockOffersRetryWithTheSameDetails() {
        let error = MRTDReadError.accessDenied(underlying: "6F00")
        #expect(NFCReadViewController.nfcSheetText(for: .readFailed(error)) == "Couldn't unlock the chip")
        #expect(error.recoveryActions(for: .mrz(SampleDocumentTrigger.mrz), interruptions: 0) == [.retry, .scanMRZ])
        #expect(error.recoveryActions(for: .can("123456"), interruptions: 0) == [.retry, .reenterCAN, .scanMRZ])
    }

    @Test(arguments: [
        ("COMPROMISED", "Signing key compromised"),
        ("POSSIBLE_MATCH", "Document not authentic"),
        ("NOT_LISTED", "Document not authentic"),
    ])
    func rejectionSaysWhenTheSigningKeyIsCompromised(status: String, title: String) throws {
        let summary = try DocumentSummary(jsonData: Data(#"""
            {"dataTrusted":false,"chipAuthenticity":0,"passiveAuth":{"status":"FAILED","compromisedKeyCheck":{"status":"\#(status)"}}}
            """#.utf8))
        let error = MRTDReadError.notAuthentic(underlying: "x", summary: summary)
        #expect(error.title == title)
        #expect(error.body.contains("compromised") == (status == "COMPROMISED"))
        #expect(NFCReadViewController.nfcSheetText(for: .readFailed(error)) == title)
        #expect(error.recoveryActions(for: .can("123456"), interruptions: 0) == [.retry])
    }

    #if targetEnvironment(simulator)
    @Test func tappingRetryAfterUnlockFailureStartsAnotherChipRead() throws {
        let reader = NFCReadViewController(nfcService: MRTDReader(), credential: .mrz(SampleDocumentTrigger.mrz))
        reader.onScanMRZ = { Issue.record("Retry opened the MRZ scanner") }
        reader.loadViewIfNeeded()
        reader.showError(.accessDenied(underlying: "6F00"))
        try tap("Try Again", in: reader)

        // The new read immediately shows the first interruption panel because the Simulator has no NFC.
        let panel = try #require(reader.view.subviews.last)
        #expect(button("Try Again", in: panel) != nil)
        #expect(button("Rescan Data Strip", in: panel) == nil)
    }
    #endif

    @Test(arguments: [true, false])
    func historyChoiceSurvivesCorrectingCAN(saveToHistory: Bool) throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let history = ScanHistoryStore(fileURL: url)
        let nav = UINavigationController(rootViewController: UIViewController())
        let coordinator = AppCoordinator(nav: nav, historyStore: history)
        let methods = try chooseScan(saveToHistory: saveToHistory, with: coordinator)
        methods.onEnterCAN?()
        let entry = try #require(nav.viewControllers.last as? CANEntryViewController)
        entry.onCANEntered?("123456")
        let reader = try #require(nav.viewControllers.last as? NFCReadViewController)
        reader.loadViewIfNeeded()
        reader.showError(.accessDenied(underlying: "test"))
        #expect(button("Scan Data Strip", in: reader.view) != nil)
        try tap("Re-enter CAN", in: reader)

        let correction = try #require(nav.viewControllers.last as? CANEntryViewController)
        #expect(correction !== entry)
        correction.onCANEntered?("654321")
        let correctedReader = try #require(nav.viewControllers.last as? NFCReadViewController)
        correctedReader.onReadComplete?(ChipData(cborData: nil, summary: nil))
        #expect(nav.viewControllers.last is DocumentViewerViewController)
        expectHistory(history, at: url, saved: saveToHistory)
    }

    @Test(arguments: [true, false])
    func historyChoiceSurvivesCameraPermissionAndMRZRescan(saveToHistory: Bool) throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let history = ScanHistoryStore(fileURL: url)
        let nav = UINavigationController(rootViewController: UIViewController())
        var cameraStatus = AVAuthorizationStatus.notDetermined
        let coordinator = AppCoordinator(nav: nav, historyStore: history,
                                         cameraStatus: { cameraStatus }, cameraAvailable: { true })
        let methods = try chooseScan(saveToHistory: saveToHistory, with: coordinator)
        methods.onScanMRZ?()
        let primer = try #require(nav.viewControllers.last as? CameraPermissionPrimerViewController)
        cameraStatus = .authorized
        primer.onGranted?()

        let scanner = try #require(nav.viewControllers.last as? MRZScanViewController)
        let mrz = MRZScanResult(mrzString: MRZLocatorTests.td3Line1 + MRZLocatorTests.td3Line2,
                                recognized: [], potentialMRZIndices: [], validMRZIndices: [], candidatesTried: 1)
        scanner.onMRZCaptured?(mrz)
        let reader = try #require(nav.viewControllers.last as? NFCReadViewController)
        reader.loadViewIfNeeded()
        reader.showError(.accessDenied(underlying: "test"))
        try tap("Rescan Data Strip", in: reader)
        let rescan = try #require(nav.viewControllers.last as? MRZScanViewController)
        #expect(rescan !== scanner)

        // Results from the rejected scan can still arrive after the user chooses to rescan.
        let chip = ChipData(cborData: nil, summary: nil)
        scanner.onMRZCaptured?(mrz)
        reader.onReadComplete?(chip)
        #expect(nav.viewControllers.last === rescan)
        expectHistory(history, at: url, saved: false)

        rescan.onMRZCaptured?(mrz)
        let secondReader = try #require(nav.viewControllers.last as? NFCReadViewController)
        #expect(secondReader !== reader)
        secondReader.onReadComplete?(chip)
        #expect(nav.viewControllers.last is DocumentViewerViewController)
        expectHistory(history, at: url, saved: saveToHistory)
    }

    @Test func rescanAfterTwoInterruptionsInvokesScanner() throws {
        let reader = NFCReadViewController(nfcService: MRTDReader(), credential: .mrz(SampleDocumentTrigger.mrz))
        reader.loadViewIfNeeded()
        var scanned = false
        var cancelled = false
        reader.onScanMRZ = { scanned = true }
        reader.onCancel = { cancelled = true }

        reader.showError(.interrupted(underlying: "test"))
        #expect(button("Rescan Data Strip", in: reader.view) == nil)
        reader.showError(.interrupted(underlying: "test"))
        try tap("Rescan Data Strip", in: reader)
        #expect(scanned)
        #expect(!cancelled)
    }

    @Test func unusableCANOffersTheDataStrip() throws {
        let reader = NFCReadViewController(nfcService: MRTDReader(), credential: .can("123456"))
        reader.loadViewIfNeeded()
        var scanned = false
        reader.onScanMRZ = { scanned = true }
        reader.showError(.credentialNotUsable(underlying: "test"))
        try tap("Scan Data Strip", in: reader)
        #expect(scanned)
        #expect(button("Re-enter CAN", in: reader.view) == nil)
    }

    private func chooseScan(saveToHistory: Bool, with coordinator: AppCoordinator) throws -> DocumentTypeViewController {
        coordinator.startPassportFlow()
        let welcome = try #require(coordinator.nav.viewControllers.last as? WelcomeViewController)
        try tap(saveToHistory ? "Scan and Save to History" : "Scan Without Saving", in: welcome)
        return try #require(coordinator.nav.viewControllers.last as? DocumentTypeViewController)
    }

    private func expectHistory(_ history: ScanHistoryStore, at url: URL, saved: Bool) {
        let reloaded = ScanHistoryStore(fileURL: url)
        reloaded.load()
        let expectedCount = saved ? 1 : 0
        #expect(history.all().count == expectedCount)
        #expect(reloaded.all().count == expectedCount)
        #expect(FileManager.default.fileExists(atPath: url.path) == saved)
    }

    private func tap(_ title: String, in controller: UIViewController) throws {
        let control = try #require(button(title, in: controller.view))
        control.sendActions(for: .primaryActionTriggered)
    }

    private func button(_ title: String, in view: UIView) -> UIButton? {
        if let button = view as? UIButton, button.configuration?.title == title { return button }
        for subview in view.subviews {
            if let match = button(title, in: subview) { return match }
        }
        return nil
    }
}
