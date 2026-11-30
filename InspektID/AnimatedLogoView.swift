//
//  AnimatedLogoView.swift
//  InspektID
//

import UIKit

/// The home screen mark: a document silhouette inside a viewfinder frame, with a
/// scan line that sweeps down the page and hands off to a checkmark — "scan" then
/// "verify" in the same motion the app actually performs.
final class AnimatedLogoView: UIView {

    private let viewfinderLayer = CAShapeLayer()
    private let documentLayer = CAShapeLayer()
    private let documentMaskLayer = CAShapeLayer()
    private let scanClipView = UIView()
    private let scanBarView = UIView()
    private let scanGradient = CAGradientLayer()
    private let badgeBackground = UIView()
    private let badgeIcon = UIImageView(image: UIImage(systemName: "checkmark.circle.fill"))

    private var isAnimating = false
    private var documentRect: CGRect = .zero

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    override var intrinsicContentSize: CGSize { CGSize(width: 84, height: 84) }

    // MARK: - Setup

    private func setup() {
        isAccessibilityElement = true
        accessibilityLabel = "Inspekt.ID"
        accessibilityTraits = .image

        viewfinderLayer.fillColor = nil
        viewfinderLayer.lineCap = .round
        layer.addSublayer(viewfinderLayer)

        documentLayer.fillColor = UIColor.secondarySystemBackground.cgColor
        layer.addSublayer(documentLayer)

        documentMaskLayer.fillColor = UIColor.black.cgColor

        scanClipView.clipsToBounds = true
        scanClipView.layer.mask = documentMaskLayer
        addSubview(scanClipView)

        scanGradient.startPoint = CGPoint(x: 0.5, y: 0)
        scanGradient.endPoint = CGPoint(x: 0.5, y: 1)
        scanGradient.locations = [0, 0.5, 1]
        scanBarView.layer.addSublayer(scanGradient)
        scanBarView.alpha = 0
        scanClipView.addSubview(scanBarView)

        badgeBackground.backgroundColor = .systemBackground
        badgeBackground.alpha = 0
        addSubview(badgeBackground)

        badgeIcon.tintColor = .systemGreen
        badgeIcon.contentMode = .scaleAspectFit
        badgeIcon.alpha = 0
        addSubview(badgeIcon)

        NotificationCenter.default.addObserver(
            self, selector: #selector(reduceMotionChanged),
            name: UIAccessibility.reduceMotionStatusDidChangeNotification, object: nil
        )
    }

    override func tintColorDidChange() {
        super.tintColorDidChange()
        viewfinderLayer.strokeColor = tintColor.cgColor
        documentLayer.strokeColor = tintColor.cgColor
        scanGradient.colors = [
            UIColor.clear.cgColor,
            tintColor.withAlphaComponent(0.9).cgColor,
            UIColor.clear.cgColor
        ]
    }

    // MARK: - Layout

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 0, bounds.height > 0 else { return }

        let side = min(bounds.width, bounds.height)
        let strokeWidth = max(2, side * 0.045)
        viewfinderLayer.lineWidth = strokeWidth
        documentLayer.lineWidth = max(1.5, side * 0.03)

        // Four corner brackets, like a camera viewfinder, framing the whole mark.
        let bracketInset = strokeWidth / 2
        let bracketLength = side * 0.18
        let corners = CGRect(x: bracketInset, y: bracketInset,
                              width: bounds.width - bracketInset * 2,
                              height: bounds.height - bracketInset * 2)
        let bracketPath = UIBezierPath()
        for corner in [corners.origin,
                       CGPoint(x: corners.maxX, y: corners.minY),
                       CGPoint(x: corners.minX, y: corners.maxY),
                       CGPoint(x: corners.maxX, y: corners.maxY)] {
            let dx: CGFloat = corner.x == corners.minX ? 1 : -1
            let dy: CGFloat = corner.y == corners.minY ? 1 : -1
            bracketPath.move(to: CGPoint(x: corner.x, y: corner.y + bracketLength * dy))
            bracketPath.addLine(to: corner)
            bracketPath.addLine(to: CGPoint(x: corner.x + bracketLength * dx, y: corner.y))
        }
        viewfinderLayer.path = bracketPath.cgPath
        viewfinderLayer.frame = bounds

        // The document: a rounded page with a folded top-right corner, plus two
        // text-line strokes, all in one path so it reads as a single glyph.
        let docWidth = side * 0.5
        let docHeight = side * 0.62
        documentRect = CGRect(x: bounds.midX - docWidth / 2,
                               y: bounds.midY - docHeight / 2,
                               width: docWidth, height: docHeight)
        let fold = docWidth * 0.32
        let radius = docWidth * 0.12

        let doc = UIBezierPath()
        doc.move(to: CGPoint(x: documentRect.minX + radius, y: documentRect.minY))
        doc.addLine(to: CGPoint(x: documentRect.maxX - fold, y: documentRect.minY))
        doc.addLine(to: CGPoint(x: documentRect.maxX, y: documentRect.minY + fold))
        doc.addLine(to: CGPoint(x: documentRect.maxX, y: documentRect.maxY - radius))
        doc.addArc(withCenter: CGPoint(x: documentRect.maxX - radius, y: documentRect.maxY - radius),
                   radius: radius, startAngle: 0, endAngle: .pi / 2, clockwise: true)
        doc.addLine(to: CGPoint(x: documentRect.minX + radius, y: documentRect.maxY))
        doc.addArc(withCenter: CGPoint(x: documentRect.minX + radius, y: documentRect.maxY - radius),
                   radius: radius, startAngle: .pi / 2, endAngle: .pi, clockwise: true)
        doc.addLine(to: CGPoint(x: documentRect.minX, y: documentRect.minY + radius))
        doc.addArc(withCenter: CGPoint(x: documentRect.minX + radius, y: documentRect.minY + radius),
                   radius: radius, startAngle: .pi, endAngle: .pi * 1.5, clockwise: true)
        doc.close()

        let lineInsetX = docWidth * 0.18
        let lineSpacing = docHeight * 0.16
        let firstLineY = documentRect.minY + docHeight * 0.48
        for (index, widthFactor) in [1.0, 0.6].enumerated() {
            let y = firstLineY + CGFloat(index) * lineSpacing
            let lineRect = CGRect(x: documentRect.minX + lineInsetX, y: y,
                                   width: (docWidth - lineInsetX * 2) * widthFactor,
                                   height: max(1.5, docHeight * 0.045))
            doc.append(UIBezierPath(roundedRect: lineRect, cornerRadius: lineRect.height / 2))
        }

        documentLayer.path = doc.cgPath
        documentLayer.frame = bounds
        documentMaskLayer.path = doc.cgPath
        documentMaskLayer.frame = bounds
        scanClipView.frame = bounds

        let barHeight = docHeight * 0.5
        scanBarView.frame = CGRect(x: documentRect.minX, y: -barHeight,
                                    width: docWidth, height: barHeight)
        scanGradient.frame = scanBarView.bounds

        let badgeDiameter = side * 0.34
        let badgeFrame = CGRect(x: documentRect.maxX - badgeDiameter * 0.65,
                                 y: documentRect.maxY - badgeDiameter * 0.65,
                                 width: badgeDiameter, height: badgeDiameter)
        badgeBackground.frame = badgeFrame
        badgeBackground.layer.cornerRadius = badgeDiameter / 2
        badgeIcon.frame = badgeFrame.insetBy(dx: badgeDiameter * 0.06, dy: badgeDiameter * 0.06)

        tintColorDidChange()
    }

    // MARK: - Animation

    func startAnimating() {
        guard !isAnimating else { return }
        isAnimating = true
        runCycle()
    }

    func stopAnimating() {
        isAnimating = false
        layer.removeAllAnimations()
        scanBarView.layer.removeAllAnimations()
        scanBarView.alpha = 0
    }

    @objc private func reduceMotionChanged() {
        if isAnimating {
            stopAnimating()
            startAnimating()
        }
    }

    private func runCycle() {
        guard isAnimating else { return }

        guard !UIAccessibility.isReduceMotionEnabled else {
            // Static, settled state: no sweeping, checkmark present.
            badgeBackground.alpha = 1
            badgeIcon.alpha = 1
            return
        }

        let travel = documentRect.height + scanBarView.bounds.height
        scanBarView.transform = .identity
        scanBarView.alpha = 1
        badgeBackground.alpha = 0
        badgeIcon.alpha = 0
        badgeIcon.transform = CGAffineTransform(scaleX: 0.6, y: 0.6)

        UIView.animate(withDuration: 1.1, delay: 0, options: [.curveEaseInOut], animations: {
            self.scanBarView.transform = CGAffineTransform(translationX: 0, y: travel)
        }, completion: { [weak self] _ in
            self?.showBadge()
        })
    }

    /// Fades the scan bar out and springs the checkmark badge in.
    private func showBadge() {
        guard isAnimating else { return }
        UIView.animate(withDuration: 0.2) { self.scanBarView.alpha = 0 }
        UIView.animate(
            withDuration: 0.45, delay: 0.05,
            usingSpringWithDamping: 0.6, initialSpringVelocity: 0.4,
            options: [], animations: {
                self.badgeBackground.alpha = 1
                self.badgeIcon.alpha = 1
                self.badgeIcon.transform = .identity
            }, completion: { [weak self] _ in
                self?.hideBadge()
            }
        )
    }

    /// Holds the badge for a second, fades it out, then starts the next cycle.
    private func hideBadge() {
        guard isAnimating else { return }
        UIView.animate(withDuration: 0.3, delay: 1.0, animations: {
            self.badgeBackground.alpha = 0
            self.badgeIcon.alpha = 0
        }, completion: { [weak self] _ in
            self?.runCycle()
        })
    }
}
