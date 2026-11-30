import GmrtdKit
import Testing
import UIKit
@testable import InspektID

@MainActor
struct ScanFlowTests {
    @Test(arguments: [true, false])
    func historyChoiceSurvivesCorrectingCAN(saveToHistory: Bool) throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let history = ScanHistoryStore(fileURL: url)
        let nav = UINavigationController(rootViewController: UIViewController())
        let coordinator = AppCoordinator(nav: nav, historyStore: history)
        coordinator.startPassportFlow()

        let welcome = try #require(nav.viewControllers.last as? WelcomeViewController)
        try tap(saveToHistory ? "Scan and Save to History" : "Scan Without Saving", in: welcome)
        let methods = try #require(nav.viewControllers.last as? DocumentTypeViewController)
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

        let reloaded = ScanHistoryStore(fileURL: url)
        reloaded.load()
        let expectedCount = saveToHistory ? 1 : 0
        #expect(history.all().count == expectedCount)
        #expect(reloaded.all().count == expectedCount)
        #expect(FileManager.default.fileExists(atPath: url.path) == saveToHistory)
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
