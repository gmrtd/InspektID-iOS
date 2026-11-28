//
//  MRZScanViewController.swift
//  InspektID
//
//  Created by Oscar Sanderson on 8/9/25.
//

import UIKit
import AVFoundation
import ImageIO

final class MRZScanViewController: UIViewController {
    private let ocrService: MRZOCRService
    var onMRZCaptured: ((MRZScanResult) -> Void)?

    private let session = AVCaptureSession()
    private var videoOutput = AVCaptureVideoDataOutput()
    private let overlay = MRZOverlayView()
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private var throttle = false
    private var didAutoAdvance = false

    private var captureDevice: AVCaptureDevice?
    private let torchButton = UIButton(type: .system)

    private let videoQueue = DispatchQueue(label: "mrz.video.queue")

    private var scanStartDate = Date()

    // Orientation tracking for Vision + mapping
    private var currentImageOrientation: CGImagePropertyOrientation = .right

    // Pause OCR during rotation; discard stale results using a generation counter
    private var isPausedForRotation = false
    private var generation: UInt64 = 0

    init(ocrService: MRZOCRService) {
        self.ocrService = ocrService
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        setupCamera()
        setupOverlay()
        setupTorchButton()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)

        scanStartDate = Date()
        updateVideoOrientation()

        videoQueue.async {
            self.session.startRunning()
        }

        didAutoAdvance = false
        overlay.showSuccessOverlay = false
        overlay.guideText = "Place the bottom of your document face-up in the frame"
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if !didAutoAdvance {
            AppAnalytics.log("mrz_scan_abandoned", [
                "duration_seconds": Date().timeIntervalSince(scanStartDate),
            ])
        }
        turnOffTorch()
        // stopRunning() blocks, so call it off the main thread.
        videoQueue.async {
            self.session.stopRunning()
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
    }

    override func viewWillTransition(to size: CGSize, with coordinator: UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        isPausedForRotation = true
        generation &+= 1

        // Optional: clear overlay during rotation
        overlay.recognizedBoxes = []
        overlay.potentialMRZBoxes = []
        overlay.validMRZBoxes = []

        coordinator.animate(alongsideTransition: { _ in
            self.updateVideoOrientation()
            self.previewLayer?.frame = self.view.bounds
        }, completion: { _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                self.isPausedForRotation = false
            }
        })
    }

    private func setupOverlay() {
        overlay.translatesAutoresizingMaskIntoConstraints = false
        overlay.isOpaque = false
        view.addSubview(overlay)
        NSLayoutConstraint.activate([
            overlay.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            overlay.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            overlay.topAnchor.constraint(equalTo: view.topAnchor),
            overlay.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        // Trust footer — sits over the dark camera scrim at the bottom of the screen
        let trustLabel = UILabel()
        trustLabel.text          = "Your data is processed on this device only."
        trustLabel.font          = .preferredFont(forTextStyle: .footnote)
        trustLabel.textColor     = UIColor.white.withAlphaComponent(0.70)
        trustLabel.textAlignment = .center
        trustLabel.numberOfLines = 0
        trustLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(trustLabel)
        NSLayoutConstraint.activate([
            trustLabel.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
            trustLabel.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
            trustLabel.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12),
        ])
    }

    private func setupTorchButton() {
        guard captureDevice?.hasTorch == true else { return }

        let symbolConfig = UIImage.SymbolConfiguration(pointSize: 20, weight: .medium)
        torchButton.setImage(UIImage(systemName: "bolt.slash.fill", withConfiguration: symbolConfig), for: .normal)
        torchButton.tintColor = .white
        torchButton.backgroundColor = UIColor.black.withAlphaComponent(0.45)
        torchButton.layer.cornerRadius = 22
        torchButton.accessibilityLabel = "Torch"
        torchButton.translatesAutoresizingMaskIntoConstraints = false
        torchButton.addTarget(self, action: #selector(torchToggled), for: .touchUpInside)
        view.addSubview(torchButton)

        NSLayoutConstraint.activate([
            torchButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            torchButton.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
            torchButton.widthAnchor.constraint(equalToConstant: 44),
            torchButton.heightAnchor.constraint(equalToConstant: 44),
        ])
    }

    @objc private func torchToggled() {
        guard let device = captureDevice, device.hasTorch else { return }
        let targetMode: AVCaptureDevice.TorchMode = device.torchMode == .on ? .off : .on
        do {
            try device.lockForConfiguration()
            device.torchMode = targetMode
            device.unlockForConfiguration()
        } catch { return }
        updateTorchButton()
    }

    private func updateTorchButton() {
        let isOn = captureDevice?.torchMode == .on
        let symbolConfig = UIImage.SymbolConfiguration(pointSize: 20, weight: .medium)
        let imageName = isOn ? "bolt.fill" : "bolt.slash.fill"
        torchButton.setImage(UIImage(systemName: imageName, withConfiguration: symbolConfig), for: .normal)
        torchButton.tintColor = isOn ? .black : .white
        torchButton.backgroundColor = isOn
            ? UIColor.systemYellow.withAlphaComponent(0.90)
            : UIColor.black.withAlphaComponent(0.45)
    }

    private func turnOffTorch() {
        guard let device = captureDevice, device.hasTorch, device.torchMode == .on else { return }
        // If the device can't be locked the torch stays on, and the button keeps showing that.
        if (try? device.lockForConfiguration()) != nil {
            device.torchMode = .off
            device.unlockForConfiguration()
        }
        updateTorchButton()
    }

    private func setupCamera() {
        session.beginConfiguration()
        session.sessionPreset = .high

        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else {
            // Friendly empty state if no camera (e.g., Simulator)
            let msg = UILabel()
            msg.text = "Camera unavailable.\nEnable camera access in Settings to continue."
            msg.textAlignment = .center
            msg.numberOfLines = 0
            msg.textColor = .secondaryLabel
            msg.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(msg)
            NSLayoutConstraint.activate([
                msg.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
                msg.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
                msg.centerYAnchor.constraint(equalTo: view.centerYAnchor)
            ])
            session.commitConfiguration()
            return
        }
        session.addInput(input)
        captureDevice = device

        videoOutput.setSampleBufferDelegate(self, queue: DispatchQueue(label: "mrz.camera.queue"))
        videoOutput.alwaysDiscardsLateVideoFrames = true
        if session.canAddOutput(videoOutput) { session.addOutput(videoOutput) }

        let preview = AVCaptureVideoPreviewLayer(session: session)
        preview.videoGravity = .resizeAspectFill
        preview.frame = view.bounds
        view.layer.insertSublayer(preview, at: 0)
        self.previewLayer = preview

        session.commitConfiguration()
        updateVideoOrientation()
    }

    private func updateVideoOrientation() {
        let angle = rotationAngle(for: interfaceOrientation())
        for connection in [previewLayer?.connection, videoOutput.connection(with: .video)] {
            guard let connection, connection.isVideoRotationAngleSupported(angle) else { continue }
            connection.videoRotationAngle = angle
        }
        currentImageOrientation = exifOrientation(from: interfaceOrientation())
    }

    private func rotationAngle(for orientation: AVCaptureVideoOrientation) -> CGFloat {
        switch orientation {
        case .portrait:           return 90
        case .portraitUpsideDown: return 270
        case .landscapeRight:     return 0
        case .landscapeLeft:      return 180
        @unknown default:        return 90
        }
    }

    private func interfaceOrientation() -> AVCaptureVideoOrientation {
        if let o = view.window?.windowScene?.interfaceOrientation {
            switch o {
            case .portrait: return .portrait
            case .portraitUpsideDown: return .portraitUpsideDown
            case .landscapeLeft: return .landscapeLeft
            case .landscapeRight: return .landscapeRight
            default: return .portrait
            }
        }
        switch UIDevice.current.orientation {
        case .landscapeLeft:  return .landscapeRight
        case .landscapeRight: return .landscapeLeft
        case .portraitUpsideDown: return .portraitUpsideDown
        default: return .portrait
        }
    }

    private func exifOrientation(from videoOrientation: AVCaptureVideoOrientation) -> CGImagePropertyOrientation {
        switch videoOrientation {
        case .portrait:            return .right
        case .portraitUpsideDown:  return .left
        case .landscapeRight:      return .up
        case .landscapeLeft:       return .down
        @unknown default:          return .right
        }
    }

    private func handleResult(_ result: Result<(scan: MRZScanResult, gen: UInt64), MRZOCRServiceError>) {
        guard let preview = previewLayer else { return }

        switch result {
        case .success(let payload):
            guard payload.gen == generation, !isPausedForRotation else { return }
            let scan = payload.scan

            // Map Vision-normalized boxes (origin bottom-left) → portrait-upright (top-left) → layer rects
            let recognizedBoxes = scan.recognized
                .map { rotateNormalizedRect($0.bbox, for: currentImageOrientation) }
                .map { preview.layerRectConverted(fromMetadataOutputRect: $0) }

            let potentialBoxes = scan.potentialMRZIndices
                .map { scan.recognized[$0].bbox }
                .map { rotateNormalizedRect($0, for: currentImageOrientation) }
                .map { preview.layerRectConverted(fromMetadataOutputRect: $0) }

            let validBoxes = scan.validMRZIndices
                .map { scan.recognized[$0].bbox }
                .map { rotateNormalizedRect($0, for: currentImageOrientation) }
                .map { preview.layerRectConverted(fromMetadataOutputRect: $0) }

            overlay.recognizedBoxes = recognizedBoxes
            overlay.potentialMRZBoxes = potentialBoxes
            overlay.validMRZBoxes = validBoxes

            // 4.1 — Real-time contextual hint driven by scan state
            if scan.mrzString == nil {
                if scan.recognized.isEmpty {
                    overlay.guideText = "Move closer to your document"
                } else if scan.potentialMRZIndices.isEmpty {
                    overlay.guideText = "Scan the bottom strip, not the photo page"
                } else {
                    overlay.guideText = "Almost — hold still"
                }
            }

            // 4.3 — Success: show confirmation overlay then auto-advance
            if scan.mrzString != nil, !didAutoAdvance, let mrzString = scan.mrzString {
                logMRZScanCompleted(mrzString: mrzString, candidatesTried: scan.candidatesTried)
                didAutoAdvance = true

                // Freeze hint text and show green checkmark overlay
                overlay.guideText = "Data strip scanned ✓"
                overlay.showSuccessOverlay = true

                turnOffTorch()
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()

                // 800ms gives the user time to register the success moment
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.80) {
                    self.onMRZCaptured?(MRZScanResult(
                        mrzString: mrzString,
                        recognized: scan.recognized,
                        potentialMRZIndices: scan.potentialMRZIndices,
                        validMRZIndices: scan.validMRZIndices,
                        candidatesTried: scan.candidatesTried
                    ))
                }
            }
        case .failure:
            break
        }
    }

    private func logMRZScanCompleted(mrzString: String, candidatesTried: Int) {
        let format: String
        switch mrzString.count {
        case 88: format = "td3"
        case 90: format = "td1"
        case 72: format = "td2"
        default: format = "unknown"
        }
        AppAnalytics.log("mrz_scan_completed", [
            "mrz_format": format,
            "document_type": String(mrzString.prefix(1)),
            "issuing_state": String(mrzString.dropFirst(2).prefix(3)),
            "duration_seconds": Date().timeIntervalSince(scanStartDate),
            "candidates_tried": candidatesTried,
        ])
    }

    // Rotate Vision's normalized bbox (origin bottom-left) into portrait-upright normalized space (origin top-left)
    private func rotateNormalizedRect(_ r: CGRect, for orientation: CGImagePropertyOrientation) -> CGRect {        
        let x = r.origin.x, y = r.origin.y, w = r.width, h = r.height
        switch orientation {
        case .right: // portrait
            return CGRect(x: x, y: 1 - y - h, width: w, height: h)
        case .left: // portrait upside-down
            let rx = 1 - x - w
            let ry = y
            return CGRect(x: rx, y: 1 - ry - h, width: w, height: h)
        case .up: // landscapeRight
            let rx = y
            let ry = x
            let rw = h
            let rh = w
            return CGRect(x: rx, y: 1 - ry - rh, width: rw, height: rh)
        case .down: // landscapeLeft
            let rx = 1 - y - h
            let ry = 1 - x - w
            let rw = h
            let rh = w
            return CGRect(x: rx, y: 1 - ry - rh, width: rw, height: rh)
        default:
            return CGRect(x: x, y: 1 - y - h, width: w, height: h)
        }
    }
}

extension MRZScanViewController: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput,
                       didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        guard !isPausedForRotation else { return }
        guard !throttle, let pb = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }

        // throttle
        throttle = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.20) { [weak self] in self?.throttle = false }

        let myGen = generation
        let orientation = currentImageOrientation

        ocrService.processFrame(pb, orientation: orientation) { [weak self] res in
            guard let self else { return }
            switch res {
            case .success(let scan):
                DispatchQueue.main.async { self.handleResult(.success((scan: scan, gen: myGen))) }
            case .failure(let err):
                DispatchQueue.main.async { self.handleResult(.failure(err)) }
            }
        }
    }
}
