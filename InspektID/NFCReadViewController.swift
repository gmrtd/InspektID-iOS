//
//  NFCReadViewController.swift
//  InspektID
//
//  Created by Oscar Sanderson on 8/9/25.
//

import UIKit

import CoreNFC

import GmrtdKit

// MARK: - NFC sheet copy

extension NFCReadViewController {
    nonisolated static let positioningInstruction = "Hold the top of your phone flat on the document — keep it still."

    /// Text for the system NFC sheet, via `MRTDReader.alertMessageProvider`, so the sheet
    /// matches this screen's wording: the same positioning instruction, and on failure the
    /// same title as the in-app error panel. `nil` keeps GmrtdKit's built-in text.
    nonisolated static func nfcSheetText(for message: MRTDAlertMessage) -> String? {
        switch message {
        case .holdNearReader: return positioningInstruction
        case .readFailed(let error): return error.title
        default: return nil
        }
    }
}

// MARK: - Error copy

enum NFCRecoveryAction {
    case retry
    case reenterCAN
    case scanMRZ

    func title(for credential: MRTDCredential) -> String {
        switch self {
        case .retry: return "Try Again"
        case .reenterCAN: return "Re-enter CAN"
        case .scanMRZ:
            if case .mrz = credential { return "Rescan Data Strip" }
            return "Scan Data Strip"
        }
    }
}

/// UI copy for GmrtdKit's typed read-error taxonomy. E3 = chip not detected (positioning),
/// E4 = read interrupted (motion/signal), E5 = chip type unsupported, E9 = unlock failed
/// (wrong MRZ/CAN or lost contact during authentication), E10 = credential not usable
/// (e.g. a CAN without PACE).
extension MRTDReadError {
    var title: String {
        switch self {
        case .notDetected: return "Chip not detected"
        case .interrupted: return "Read interrupted"
        case .unsupported: return "Chip not recognised"
        case .accessDenied: return "Couldn't unlock the chip"
        case .credentialNotUsable: return "Use the MRZ instead"
        case .notAuthentic(_, let summary) where isSignedWithCompromisedKey(summary): return "Signing key compromised"
        case .notAuthentic: return "Document not authentic"
        case .invalidAAChallenge: return "Internal error"
        case .summaryDecodingFailed: return "Internal error"
        }
    }

    var body: String {
        switch self {
        case .notDetected:
            return "Try moving the phone slowly across the document."
        case .interrupted:
            return "The chip read was cut short — usually because the phone moved. Try again and keep the phone still."
        case .unsupported:
            return "The chip wasn't recognised as a standard biometric chip. Make sure your document is biometric and try again."
        case .accessDenied:
            return "Keep the top of your phone against the document and try again. If the chip still won't unlock, check the printed details."
        case .credentialNotUsable:
            return "Scan the data strip on your document to unlock the chip."
        case .notAuthentic(_, let summary) where isSignedWithCompromisedKey(summary):
            return "The chip was read, but the key that signed its data is known to be compromised, so the signature can't show that the document is genuine. It may still be genuine: confirm it another way. Scanning it again won't change this."
        case .notAuthentic:
            return "The chip was read, but the document couldn't be verified as authentic. Scanning it again won't change this."
        case .invalidAAChallenge:
            return "Something went wrong before the scan could start. Please try again."
        case .summaryDecodingFailed:
            return "Something went wrong while processing the scan. Please try again."
        }
    }

    // The document isn't necessarily forged, so the user is told why it was rejected.
    private func isSignedWithCompromisedKey(_ summary: DocumentSummary?) -> Bool {
        summary?.passiveAuth?.compromisedKeyCheck?.status == .compromised
    }

    func recoveryActions(for credential: MRTDCredential, interruptions: Int) -> [NFCRecoveryAction] {
        switch self {
        case .accessDenied:
            if case .can = credential { return [.retry, .reenterCAN, .scanMRZ] }
            return [.retry, .scanMRZ]
        case .credentialNotUsable:
            return [.scanMRZ]
        case .interrupted where interruptions >= 2:
            return [.retry, .scanMRZ]
        default:
            return [.retry]
        }
    }
}

final class NFCReadViewController: UIViewController {
    private let nfcService: MRTDReader
    private let credential: MRTDCredential
    var onReadComplete: ((ChipData) -> Void)?
    var onCancel: (() -> Void)?
    var onScanMRZ: (() -> Void)?
    var onEnterCAN: (() -> Void)?

    // Pre-scan instruction UI (visible before session starts)
    private let diagram = NFCPositioningDiagramView(variant: .full)
    private let instructionStack = UIStackView()
    private let startButton = UIButton(type: .system)

    // In-progress UI (visible once session is running)
    private let statusLabel = UILabel()
    private let progressBar = UIProgressView(progressViewStyle: .default)

    // Haptic heartbeat — fires every 1.5s while chip is being read
    // to discourage the user from moving the phone
    private var hapticTimer: Timer?

    // Stored so ARC keeps it alive; prepared early to guarantee it fires on detection.
    // UIImpactFeedbackGenerator is used rather than UINotificationFeedbackGenerator
    // because the system NFC sheet suppresses notification-class haptics from the app.
    private let chipDetectedHaptic = UIImpactFeedbackGenerator(style: .medium)

    // Watchdog: guarantees the user always gets a recoverable error if the
    // NFC session hangs (e.g. semaphore timeout cascades, library deadlock).
    private var watchdogItem: DispatchWorkItem?
    private var sessionFinished = false

    // Error escalation counters
    private var consecutiveE3Count = 0   // resets on success
    private var totalE4Count = 0          // never resets — drives "Rescan" escalation
    private var nfcAttemptCount = 0       // total attempts this session

    // AID iOS auto-selected on the tag during polling, captured at connect time
    // (before gmrtd is invoked). Nil until a chip actually connects this attempt.
    private var selectedAID: String?

    // Inline error panel (E3 / E4)
    private var errorPanel: UIView?

    init(nfcService: MRTDReader, credential: MRTDCredential) {
        self.nfcService = nfcService
        self.credential = credential
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground

        navigationItem.rightBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .cancel,
            target: self,
            action: #selector(cancelTapped)
        )

        setupInstructionUI()
        setupStatusUI()
        showPreScanState()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        diagram.startAnimating()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        diagram.stopAnimating()
    }

    // MARK: - UI Setup

    private func setupInstructionUI() {
        // Step 1 row
        let step1 = makeStepRow(
            number: "1",
            text: "Hold your passport with the front cover facing up."
        )
        // Step 2 row
        let step2 = makeStepRow(
            number: "2",
            text: "Place the top of your phone flat on the document. Slide it slowly until the phone responds."
        )

        instructionStack.axis = .vertical
        instructionStack.spacing = 20
        instructionStack.alignment = .fill
        instructionStack.addArrangedSubview(step1)
        instructionStack.addArrangedSubview(step2)

        // Start button
        startButton.setTitle("Start Chip Scan", for: .normal)
        startButton.titleLabel?.font = .preferredFont(forTextStyle: .headline)
        startButton.backgroundColor = view.tintColor
        startButton.setTitleColor(.white, for: .normal)
        startButton.layer.cornerRadius = 12
        startButton.contentEdgeInsets = UIEdgeInsets(top: 14, left: 24, bottom: 14, right: 24)
        startButton.addTarget(self, action: #selector(startTapped), for: .touchUpInside)

        // Diagram sits above the step rows
        diagram.translatesAutoresizingMaskIntoConstraints = false

        let outerStack = UIStackView(arrangedSubviews: [diagram, instructionStack, startButton])
        outerStack.axis = .vertical
        outerStack.spacing = 24
        outerStack.alignment = .center
        outerStack.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(outerStack)
        NSLayoutConstraint.activate([
            outerStack.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
            outerStack.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
            outerStack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            diagram.leadingAnchor.constraint(equalTo: outerStack.leadingAnchor),
            diagram.trailingAnchor.constraint(equalTo: outerStack.trailingAnchor),
            diagram.heightAnchor.constraint(equalTo: diagram.widthAnchor, multiplier: 1), // square
            startButton.leadingAnchor.constraint(equalTo: outerStack.leadingAnchor),
            startButton.trailingAnchor.constraint(equalTo: outerStack.trailingAnchor),
        ])
    }

    private func setupStatusUI() {
        statusLabel.text = Self.positioningInstruction
        statusLabel.numberOfLines = 0
        statusLabel.textAlignment = .center
        statusLabel.font = .preferredFont(forTextStyle: .body)

        progressBar.progress = 0
        progressBar.isHidden = true

        let stack = UIStackView(arrangedSubviews: [statusLabel, progressBar])
        stack.axis = .vertical
        stack.spacing = 20
        stack.alignment = .fill
        stack.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
            stack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
        ])

        // Trust footer — pinned to bottom, visible in both pre-scan and scanning states
        let trustLabel = UILabel()
        trustLabel.text          = "Your data is processed on this device only."
        trustLabel.font          = .preferredFont(forTextStyle: .footnote)
        trustLabel.textColor     = .secondaryLabel
        trustLabel.textAlignment = .center
        trustLabel.numberOfLines = 0
        trustLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(trustLabel)
        NSLayoutConstraint.activate([
            trustLabel.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
            trustLabel.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
            trustLabel.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -16),
        ])
    }

    private func makeStepRow(number: String, text: String) -> UIView {
        let badge = UILabel()
        badge.text = number
        badge.font = .preferredFont(forTextStyle: .headline)
        badge.textColor = .white
        badge.textAlignment = .center
        badge.backgroundColor = view.tintColor
        badge.layer.cornerRadius = 14
        badge.layer.masksToBounds = true
        badge.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            badge.widthAnchor.constraint(equalToConstant: 28),
            badge.heightAnchor.constraint(equalToConstant: 28),
        ])

        let body = UILabel()
        body.text = text
        body.font = .preferredFont(forTextStyle: .body)
        body.numberOfLines = 0

        let row = UIStackView(arrangedSubviews: [badge, body])
        row.axis = .horizontal
        row.spacing = 12
        row.alignment = .top
        return row
    }

    // MARK: - State transitions

    private func showPreScanState() {
        instructionStack.superview?.isHidden = false   // outerStack
        startButton.superview?.isHidden = false
        statusLabel.isHidden = true
        progressBar.isHidden = true
        progressBar.progress = 0
        stopHapticTimer()
        diagram.startAnimating()
    }

    private func showScanningState() {
        startButton.superview?.isHidden = true         // outerStack
        statusLabel.isHidden = false
        statusLabel.text = Self.positioningInstruction
    }

    private func logNFCScanCompleted() {
        let authMethod: String
        switch credential {
        case .mrz: authMethod = "mrz"
        case .can: authMethod = "can"
        case .mrzi: authMethod = "mrzi"
        }
        AppAnalytics.log("nfc_scan_completed", [
            "auth_method": authMethod,
            "attempt_count": nfcAttemptCount,
            "selected_aid": selectedAID ?? "not_connected",
        ])
    }

    private func showSuccessState(then chip: ChipData) {
        let icon = UIImageView(image: UIImage(systemName: "checkmark.circle.fill"))
        icon.tintColor = .systemGreen
        icon.contentMode = .scaleAspectFit
        icon.translatesAutoresizingMaskIntoConstraints = false
        icon.widthAnchor.constraint(equalToConstant: 72).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 72).isActive = true

        let label = UILabel()
        label.text = "Chip read successfully"
        label.font = .preferredFont(forTextStyle: .title3).withTraits(.traitBold)
        label.textAlignment = .center

        let stack = UIStackView(arrangedSubviews: [icon, label])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false

        let overlay = UIView()
        overlay.backgroundColor = .systemBackground
        overlay.alpha = 0
        overlay.translatesAutoresizingMaskIntoConstraints = false
        overlay.addSubview(stack)
        view.addSubview(overlay)

        NSLayoutConstraint.activate([
            overlay.topAnchor.constraint(equalTo: view.topAnchor),
            overlay.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            overlay.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            overlay.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            stack.centerXAnchor.constraint(equalTo: overlay.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: overlay.centerYAnchor),
        ])

        // NFC sheet is already dismissed at this point, so notification haptics work.
        UINotificationFeedbackGenerator().notificationOccurred(.success)

        UIView.animate(withDuration: 0.25) { overlay.alpha = 1 }

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            self?.onReadComplete?(chip)
        }
    }

    // MARK: - Actions

    @objc private func startTapped() {
        showScanningState()
        start()
    }

    @objc private func cancelTapped() {
        let authMethod: String
        switch credential {
        case .mrz: authMethod = "mrz"
        case .can: authMethod = "can"
        case .mrzi: authMethod = "mrzi"
        }
        AppAnalytics.log("nfc_scan_abandoned", [
            "auth_method": authMethod,
            "attempt_count": nfcAttemptCount,
        ])
        nfcService.cancel()
        stopHapticTimer()
        disarmWatchdog()
        onCancel?()
    }

    // MARK: - NFC Session

    private func start() {
        nfcAttemptCount += 1
        selectedAID = nil
        #if canImport(CoreNFC)
        if !CapabilityChecker.nfcAvailable() {
            showError(.interrupted(underlying: "CapabilityChecker.nfcAvailable() is false"))
            return
        }
        #endif

        sessionFinished = false
        let attempt = nfcAttemptCount
        chipDetectedHaptic.prepare()
        armWatchdog()

        nfcService.onChipConnected = { [weak self] aid in
            DispatchQueue.main.async {
                guard let self, self.isActiveAttempt(attempt) else { return }
                self.selectedAID = aid
                self.handleChipConnected()
            }
        }
        nfcService.alertMessageProvider = { Self.nfcSheetText(for: $0) }
        nfcService.onStatus = { [weak self] status in
            DispatchQueue.main.async {
                guard let self, self.isActiveAttempt(attempt) else { return }
                self.statusLabel.text = status.defaultMessage
            }
        }

        let options = MRTDReadOptions(
            skipPace: UserDefaults.skipPaceEnabled,
            allowBacFallbackOnPaceError: UserDefaults.allowBacFallbackOnPaceErrorEnabled,
            requireAuthenticDocument: UserDefaults.requireAuthenticDocumentEnabled,
            skipImages: UserDefaults.skipImagesEnabled,
            extendedLength: UserDefaults.extendedLengthEnabled,
            includePaceInPolling: !UserDefaults.disablePacePollingEnabled
        )

        nfcService.read(credential: credential, options: options, completion: { [weak self] result in
            DispatchQueue.main.async {
                guard let self, self.isActiveAttempt(attempt) else { return }
                self.disarmWatchdog()
                self.stopHapticTimer()
                self.completeProgressBar()
                switch result {
                case .success(let readResult):
                    self.consecutiveE3Count = 0
                    self.logNFCScanCompleted()
                    self.showSuccessState(then: ChipData(cborData: readResult.cborData, summary: readResult.summary, aaChallenge: readResult.aaChallenge))
                case .failure(let err):
                    self.showError(err)
                }
            }
        })
    }

    // MARK: - Progress & haptic feedback

    private func handleChipConnected() {
        // Freeze diagram at contact frame — phone should stay on passport
        diagram.freezeAtContact()

        // Update label now that we're actively reading
        statusLabel.text = "Reading chip — keep the phone still."

        // Single success haptic: tells the user the chip responded
        // before the heartbeat rhythm begins.
        chipDetectedHaptic.impactOccurred()

        // Show progress bar and animate to 85% over 8 seconds.
        // The bar holds at 85% until the completion handler fires.
        progressBar.isHidden = false
        progressBar.setProgress(0, animated: false)
        UIView.animate(withDuration: 8.0, delay: 0, options: .curveEaseOut) {
            self.progressBar.setProgress(0.85, animated: true)
        }

        // Haptic heartbeat — light tap every 1.5s tells the user
        // the app is still working without them lifting the phone to check.
        startHapticTimer()
    }

    private func completeProgressBar() {
        UIView.animate(withDuration: 0.2) {
            self.progressBar.setProgress(1.0, animated: true)
        }
    }

    private func startHapticTimer() {
        stopHapticTimer()
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.prepare()
        hapticTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { _ in
            generator.impactOccurred()
        }
    }

    private func stopHapticTimer() {
        hapticTimer?.invalidate()
        hapticTimer = nil
    }

    // MARK: - Watchdog

    private func isActiveAttempt(_ attempt: Int) -> Bool {
        !sessionFinished && nfcAttemptCount == attempt
    }

    private func armWatchdog() {
        let item = DispatchWorkItem { [weak self] in
            guard let self, !self.sessionFinished else { return }
            self.disarmWatchdog()
            self.nfcService.cancel()
            self.showError(.interrupted(underlying: "watchdog timeout — no session completion after 30s"))
        }
        watchdogItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 30.0, execute: item)
    }

    private func disarmWatchdog() {
        sessionFinished = true
        watchdogItem?.cancel()
        watchdogItem = nil
    }

    // MARK: - Error routing

    func showError(_ typed: MRTDReadError) {
        logNFCScanFailed(typed)
        switch typed {
        case .notDetected:
            consecutiveE3Count += 1
            showErrorPanel(for: typed, expandTips: consecutiveE3Count >= 3)
        case .interrupted:
            totalE4Count += 1
            showErrorPanel(for: typed, expandTips: false)
        case .unsupported:
            showUnsupportedAlert()
        case .accessDenied, .credentialNotUsable:
            showErrorPanel(for: typed, expandTips: false)
        case .notAuthentic:
            showErrorPanel(for: typed, expandTips: false)
        case .invalidAAChallenge:
            showErrorPanel(for: typed, expandTips: false)
        case .summaryDecodingFailed:
            showErrorPanel(for: typed, expandTips: false)
        }
    }

    private func logNFCScanFailed(_ typed: MRTDReadError) {
        let errorCode: String
        switch typed {
        case .notDetected: errorCode = "e3_not_detected"
        case .interrupted: errorCode = "e4_interrupted"
        case .unsupported: errorCode = "e5_unsupported"
        case .accessDenied: errorCode = "e9_access_denied"
        case .credentialNotUsable: errorCode = "e10_credential_not_usable"
        case .notAuthentic: errorCode = "e8_not_authentic"
        case .invalidAAChallenge: errorCode = "e6_invalid_aa_challenge"
        case .summaryDecodingFailed: errorCode = "e7_summary_decoding_failed"
        }
        let authMethod: String
        switch credential {
        case .mrz: authMethod = "mrz"
        case .can: authMethod = "can"
        case .mrzi: authMethod = "mrzi"
        }
        AppAnalytics.log("nfc_scan_failed", [
            "error_code": errorCode,
            "auth_method": authMethod,
            "attempt_count": nfcAttemptCount,
            "selected_aid": selectedAID ?? "not_connected",
            // The raw CoreNFC/gmrtd message `typed` was classified from — error_code
            // is a best-effort text match (see MRTDReadError's doc comment), so this
            // is what makes a misclassification diagnosable from analytics.
            // Truncated: Firebase Analytics string param values are capped at 100 chars.
            "error_detail": Self.analyticsErrorDetail(typed.underlying),
        ])
    }

    /// The underlying error text for analytics, with anything that could be document
    /// data removed: gmrtd error messages can embed raw bytes or hashes as hex. Runs of
    /// 6+ hex characters (which also covers dates and longer numbers) are replaced before
    /// truncating; 4-character APDU status words such as 6985 are kept for diagnosis.
    static func analyticsErrorDetail(_ underlying: String?) -> String {
        guard var text = underlying, !text.isEmpty else { return "none" }
        text = text.replacingOccurrences(of: "(?i)(0x)?[0-9a-f]{6,}", with: "…", options: .regularExpression)
        // Firebase Analytics string parameter values are capped at 100 characters.
        return String(text.prefix(100))
    }

    // MARK: - E3 / E4 inline error panel

    private func showErrorPanel(for error: MRTDReadError, expandTips: Bool) {
        dismissErrorPanel(animated: false)
        showPreScanState()

        let panel = buildErrorPanel(for: error, expandTips: expandTips)
        panel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(panel)
        NSLayoutConstraint.activate([
            panel.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            panel.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            panel.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        // Slide up from below
        panel.transform = CGAffineTransform(translationX: 0, y: panel.bounds.height + 300)
        view.layoutIfNeeded()
        UIView.animate(withDuration: 0.35, delay: 0, options: .curveEaseOut) {
            panel.transform = .identity
        }

        errorPanel = panel
    }

    private func dismissErrorPanel(animated: Bool) {
        guard let panel = errorPanel else { return }
        errorPanel = nil
        panel.isUserInteractionEnabled = false
        if animated {
            UIView.animate(withDuration: 0.25, animations: {
                panel.transform = CGAffineTransform(translationX: 0, y: panel.bounds.height + 300)
            }, completion: { _ in panel.removeFromSuperview() })
        } else {
            panel.removeFromSuperview()
        }
    }

    private func buildErrorPanel(for error: MRTDReadError, expandTips: Bool) -> UIView {
        let container = UIView()
        container.backgroundColor = .secondarySystemBackground
        container.layer.cornerRadius = 20
        container.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        container.layer.shadowColor = UIColor.black.cgColor
        container.layer.shadowOpacity = 0.12
        container.layer.shadowOffset = CGSize(width: 0, height: -2)
        container.layer.shadowRadius = 8

        // Drag handle
        let handle = UIView()
        handle.backgroundColor = UIColor.separator
        handle.layer.cornerRadius = 2.5
        handle.translatesAutoresizingMaskIntoConstraints = false

        // Title
        let titleLabel = UILabel()
        titleLabel.text = error.title
        titleLabel.font = .preferredFont(forTextStyle: .title3).withTraits(.traitBold)
        titleLabel.numberOfLines = 0

        // Body
        let bodyLabel = UILabel()
        bodyLabel.text = error.body
        bodyLabel.font = .preferredFont(forTextStyle: .body)
        bodyLabel.textColor = .secondaryLabel
        bodyLabel.numberOfLines = 0

        // Content stack
        var arrangedViews: [UIView] = [titleLabel, bodyLabel]

        // E3-specific tips section
        if case .notDetected = error {
            // Compact diagram reinforces correct positioning inline
            let compactDiagram = NFCPositioningDiagramView(variant: .compact)
            compactDiagram.translatesAutoresizingMaskIntoConstraints = false
            compactDiagram.heightAnchor.constraint(equalToConstant: 120).isActive = true
            compactDiagram.startAnimating()
            arrangedViews.append(compactDiagram)

            let tipsStack = buildTipsStack()
            tipsStack.isHidden = !expandTips
            arrangedViews.append(tipsStack)

            if !expandTips {
                // "Get Help" expands the tips inline
                let helpButton = UIButton(type: .system)
                helpButton.setTitle("Get Help", for: .normal)
                helpButton.titleLabel?.font = .preferredFont(forTextStyle: .subheadline)
                helpButton.contentHorizontalAlignment = .leading
                helpButton.addAction(UIAction { [weak tipsStack, weak helpButton] _ in
                    UIView.animate(withDuration: 0.2) {
                        tipsStack?.isHidden = false
                        helpButton?.isHidden = true
                    }
                }, for: .touchUpInside)
                arrangedViews.append(helpButton)
            }
        }

        let actions = error.recoveryActions(for: credential, interruptions: totalE4Count)
        for (index, action) in actions.enumerated() {
            var config: UIButton.Configuration = index == 0 ? .filled() : .plain()
            config.buttonSize = .large
            config.cornerStyle = .large
            let primaryAction = UIAction(title: action.title(for: credential)) { [weak self] _ in
                self?.recover(using: action)
            }
            arrangedViews.append(UIButton(configuration: config, primaryAction: primaryAction))
        }

        let contentStack = UIStackView(arrangedSubviews: arrangedViews)
        contentStack.axis = .vertical
        contentStack.spacing = 16
        contentStack.alignment = .fill
        contentStack.translatesAutoresizingMaskIntoConstraints = false

        container.addSubview(handle)
        container.addSubview(contentStack)

        NSLayoutConstraint.activate([
            handle.topAnchor.constraint(equalTo: container.topAnchor, constant: 10),
            handle.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            handle.widthAnchor.constraint(equalToConstant: 36),
            handle.heightAnchor.constraint(equalToConstant: 5),

            contentStack.topAnchor.constraint(equalTo: handle.bottomAnchor, constant: 20),
            contentStack.leadingAnchor.constraint(equalTo: container.layoutMarginsGuide.leadingAnchor),
            contentStack.trailingAnchor.constraint(equalTo: container.layoutMarginsGuide.trailingAnchor),
            contentStack.bottomAnchor.constraint(equalTo: container.safeAreaLayoutGuide.bottomAnchor, constant: -24),
        ])

        return container
    }

    private func recover(using action: NFCRecoveryAction) {
        switch action {
        case .retry:
            dismissErrorPanel(animated: true)
            startTapped()
        case .reenterCAN: onEnterCAN?()
        case .scanMRZ: onScanMRZ?()
        }
    }

    private func buildTipsStack() -> UIStackView {
        let tips = [
            "Remove any cover or protective sleeve",
            "Try positioning near the spine of the document",
            "Move your phone slowly — don't hold it in one spot",
        ]
        let rows = tips.map { tip -> UIView in
            let dot = UILabel()
            dot.text = "•"
            dot.font = .preferredFont(forTextStyle: .body)
            dot.setContentHuggingPriority(.required, for: .horizontal)

            let text = UILabel()
            text.text = tip
            text.font = .preferredFont(forTextStyle: .body)
            text.textColor = .secondaryLabel
            text.numberOfLines = 0

            let row = UIStackView(arrangedSubviews: [dot, text])
            row.axis = .horizontal
            row.spacing = 8
            row.alignment = .top
            return row
        }
        let stack = UIStackView(arrangedSubviews: rows)
        stack.axis = .vertical
        stack.spacing = 8
        stack.alignment = .fill
        return stack
    }

    // MARK: - E5 unsupported chip alert

    private func showUnsupportedAlert() {
        showPreScanState()
        let ac = UIAlertController(
            title: "Chip not recognised",
            message: "This app reads biometric chips. Biometric passports have a gold chip symbol on the cover; biometric identity cards have a chip embedded in the card.\n\nIs your document biometric?",
            preferredStyle: .alert
        )
        ac.addAction(UIAlertAction(title: "Yes — Try Again", style: .default) { [weak self] _ in
            self?.showScanningState()
            self?.start()
        })
        ac.addAction(UIAlertAction(title: "My document isn't biometric", style: .cancel) { [weak self] _ in
            self?.disarmWatchdog()
            self?.onCancel?()
        })
        present(ac, animated: true)
    }
}

// MARK: - Helpers

private extension UIFont {
    func withTraits(_ traits: UIFontDescriptor.SymbolicTraits) -> UIFont {
        guard let descriptor = fontDescriptor.withSymbolicTraits(traits) else { return self }
        return UIFont(descriptor: descriptor, size: 0)
    }
}
