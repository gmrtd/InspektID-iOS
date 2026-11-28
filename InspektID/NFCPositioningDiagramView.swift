//
//  NFCPositioningDiagramView.swift
//  InspektID
//

import UIKit

/// Animated diagram showing how to hold an iPhone against a passport for chip scanning.
///
/// Three-phase loop:
///   1. Approach   — iPhone slides up and lands flat on the passport back cover.
///   2. Sweep      — iPhone makes a slow lateral pass to teach the "search" motion.
///   3. Success    — Green ring + checkmark show what a successful read looks like.
///
/// Usage:
///   let diagram = NFCPositioningDiagramView(variant: .full)
///   diagram.startAnimating()   // call in viewDidAppear
///   diagram.stopAnimating()    // call in viewDidDisappear
///   diagram.freezeAtContact()  // call when the chip session begins
final class NFCPositioningDiagramView: UIView {

    enum Variant { case full, compact }

    // MARK: - Natural coordinate space (all geometry defined here; scaled at layout time)
    //
    // Canvas: 240 × 300 pt.
    // When displayed in a square frame (intrinsicContentSize 240×240), the content
    // scales by 0.8 — everything fits with 24pt side margins.

    private static let naturalSize = CGSize(width: 240, height: 300)

    // Passport: portrait orientation, upper portion of canvas.
    // Spine strip along the left edge (bound edge of passport booklet).
    private static let passportRect = CGRect(x: 70, y: 20, width: 100, height: 145)

    // E-passport chip symbol location on the back cover.
    // Lower-centre of the back cover — where most e-passport chips are located.
    private static let chipCenter  = CGPoint(x: 120, y: 125)
    private static let chipRadius: CGFloat = 8

    // iPhone: positioned below passport, moves up to overlay the chip area.
    private static let iPhoneSize             = CGSize(width: 52, height: 96)
    private static let iPhoneRestCenterY: CGFloat    = 252   // bottom flush with canvas edge
    private static let iPhoneContactCenterY: CGFloat = 163   // antenna zone centre aligns with chip

    // Antenna zone: top 20pt of iPhone body — highlighted in blue.
    private static let antennaZoneHeight: CGFloat = 20

    // Passport colour theme
    private static let passportNavy = UIColor(red: 0.07, green: 0.13, blue: 0.45, alpha: 1.0)
    private static let passportGold = UIColor(red: 0.87, green: 0.76, blue: 0.42, alpha: 0.85)

    // MARK: - State

    private let variant: Variant
    private(set) var isAnimating = false
    private var isFrozen = false

    // MARK: - Subviews / layers

    private let contentView  = UIView()
    private let passportView = UIView()
    private let iPhoneView   = UIView()
    private var rippleLayers: [CAShapeLayer] = []
    private var nfcSignalLayers: [CAShapeLayer] = []
    private let successRingLayer  = CAShapeLayer()
    private let successCheckLayer = CAShapeLayer()
    private let sweepArrowView    = UIImageView()

    // MARK: - Init

    init(variant: Variant = .full) {
        self.variant = variant
        super.init(frame: .zero)
        backgroundColor = .clear
        clipsToBounds   = false
        buildHierarchy()
    }
    required init?(coder: NSCoder) { fatalError() }

    // MARK: - Intrinsic size

    override var intrinsicContentSize: CGSize {
        switch variant {
        case .full:    return CGSize(width: 240, height: 240)
        case .compact: return CGSize(width: 140, height: 140)
        }
    }

    // MARK: - Build

    private func buildHierarchy() {
        contentView.backgroundColor = .clear
        contentView.clipsToBounds   = false
        addSubview(contentView)

        buildPassport()
        buildIPhone()
        buildRipples()
        buildSuccessLayers()
        buildSweepArrow()
    }

    private func buildPassport() {
        passportView.frame              = Self.passportRect
        passportView.backgroundColor    = Self.passportNavy
        passportView.layer.cornerRadius = 8
        passportView.layer.borderColor  = UIColor.white.withAlphaComponent(0.18).cgColor
        passportView.layer.borderWidth  = 1
        passportView.clipsToBounds      = true

        // Left-edge spine strip (binding of passport booklet)
        let spine = CAShapeLayer()
        spine.fillColor = UIColor(red: 0.04, green: 0.08, blue: 0.28, alpha: 1.0).cgColor
        spine.path = UIBezierPath(
            rect: CGRect(x: 0, y: 0, width: 9, height: Self.passportRect.height)
        ).cgPath
        passportView.layer.addSublayer(spine)

        // Gold decorative emblem at top-centre of cover
        buildEmblem(at: CGPoint(x: Self.passportRect.width / 2, y: 38))

        // "PASSPORT" text
        let label = CATextLayer()
        label.string = "PASSPORT"
        label.fontSize = 7
        label.foregroundColor = Self.passportGold.withAlphaComponent(0.80).cgColor
        label.alignmentMode = .center
        label.contentsScale = UIScreen.main.scale
        label.frame = CGRect(x: 8, y: 62, width: Self.passportRect.width - 16, height: 10)
        passportView.layer.addSublayer(label)

        // E-passport chip symbol: chipCenter is canvas-absolute; convert to passportView-local coords
        let local = CGPoint(
            x: Self.chipCenter.x - Self.passportRect.minX,
            y: Self.chipCenter.y - Self.passportRect.minY
        )
        buildChipSymbol(at: local)

        contentView.addSubview(passportView)
    }

    /// Gold concentric-ring emblem — communicates "official travel document" at a glance.
    private func buildEmblem(at center: CGPoint) {
        let gold = Self.passportGold.cgColor

        let outer = CAShapeLayer()
        outer.fillColor   = UIColor.clear.cgColor
        outer.strokeColor = gold
        outer.lineWidth   = 0.8
        outer.path = UIBezierPath(
            arcCenter: center, radius: 16,
            startAngle: 0, endAngle: .pi * 2, clockwise: true
        ).cgPath
        passportView.layer.addSublayer(outer)

        let inner = CAShapeLayer()
        inner.fillColor   = UIColor.clear.cgColor
        inner.strokeColor = gold
        inner.lineWidth   = 0.5
        inner.path = UIBezierPath(
            arcCenter: center, radius: 10,
            startAngle: 0, endAngle: .pi * 2, clockwise: true
        ).cgPath
        passportView.layer.addSublayer(inner)

        // 8 spokes between rings
        for i in 0..<8 {
            let angle = CGFloat(i) * .pi / 4
            let spoke = CAShapeLayer()
            spoke.strokeColor = gold
            spoke.lineWidth   = 0.5
            let path = UIBezierPath()
            path.move(to:    CGPoint(x: center.x + 11 * cos(angle), y: center.y + 11 * sin(angle)))
            path.addLine(to: CGPoint(x: center.x + 15 * cos(angle), y: center.y + 15 * sin(angle)))
            spoke.path = path.cgPath
            passportView.layer.addSublayer(spoke)
        }

        let dot = CAShapeLayer()
        dot.fillColor = gold
        dot.path = UIBezierPath(
            arcCenter: center, radius: 2,
            startAngle: 0, endAngle: .pi * 2, clockwise: true
        ).cgPath
        passportView.layer.addSublayer(dot)
    }

    /// Draws the ICAO e-passport chip symbol: a gold circle containing a 2 × 3
    /// contact-pad grid. Recognisable to anyone who has seen their own passport cover.
    private func buildChipSymbol(at center: CGPoint) {
        let r = Self.chipRadius

        let circle = CAShapeLayer()
        circle.path = UIBezierPath(
            arcCenter: center, radius: r,
            startAngle: 0, endAngle: .pi * 2, clockwise: true
        ).cgPath
        circle.fillColor   = UIColor(red: 0.87, green: 0.72, blue: 0.32, alpha: 0.90).cgColor
        circle.strokeColor = UIColor(red: 0.60, green: 0.48, blue: 0.15, alpha: 1.00).cgColor
        circle.lineWidth   = 1.2
        passportView.layer.addSublayer(circle)

        // Contact pads: 2 columns × 3 rows
        let padW: CGFloat = 2.2
        let padH: CGFloat = 1.8
        let colOffsets: [CGFloat] = [-2.5, 2.5]
        let rowOffsets: [CGFloat] = [-3.5, 0, 3.5]

        for dx in colOffsets {
            for dy in rowOffsets {
                let pad = CAShapeLayer()
                pad.fillColor = UIColor(red: 0.55, green: 0.42, blue: 0.10, alpha: 0.90).cgColor
                pad.path = UIBezierPath(rect: CGRect(
                    x: center.x + dx - padW / 2,
                    y: center.y + dy - padH / 2,
                    width: padW, height: padH
                )).cgPath
                passportView.layer.addSublayer(pad)
            }
        }
    }

    private func buildIPhone() {
        let s = Self.iPhoneSize
        iPhoneView.bounds             = CGRect(origin: .zero, size: s)
        iPhoneView.center             = CGPoint(x: Self.naturalSize.width / 2,
                                                y: Self.iPhoneRestCenterY)
        iPhoneView.backgroundColor    = UIColor.systemGray6
        iPhoneView.layer.cornerRadius = 10
        iPhoneView.layer.borderColor  = UIColor.systemGray4.cgColor
        iPhoneView.layer.borderWidth  = 1
        // clipsToBounds = false so NFC arc waves can extend above the top edge.
        // The antenna fill and stripe use rounded-corner paths to compensate.
        iPhoneView.clipsToBounds      = false

        let w = s.width
        let h = s.height
        let az = Self.antennaZoneHeight

        // Antenna zone: rounded top corners to match phone outline with clipsToBounds off
        let antennaFill = CAShapeLayer()
        antennaFill.fillColor = UIColor.systemBlue.withAlphaComponent(0.28).cgColor
        antennaFill.path = UIBezierPath(
            roundedRect: CGRect(x: 0, y: 0, width: w, height: az),
            byRoundingCorners: [.topLeft, .topRight],
            cornerRadii: CGSize(width: 10, height: 10)
        ).cgPath
        iPhoneView.layer.addSublayer(antennaFill)

        // Solid blue top stripe
        let stripe = CAShapeLayer()
        stripe.fillColor = UIColor.systemBlue.withAlphaComponent(0.70).cgColor
        stripe.path = UIBezierPath(
            roundedRect: CGRect(x: 0, y: 0, width: w, height: 2),
            byRoundingCorners: [.topLeft, .topRight],
            cornerRadii: CGSize(width: 10, height: 10)
        ).cgPath
        iPhoneView.layer.addSublayer(stripe)

        // Camera notch
        let cam = CAShapeLayer()
        cam.fillColor = UIColor.systemGray4.cgColor
        cam.path = UIBezierPath(
            roundedRect: CGRect(x: (w - 10) / 2, y: 5, width: 10, height: 4),
            cornerRadius: 2
        ).cgPath
        iPhoneView.layer.addSublayer(cam)

        // Home bar
        let home = CAShapeLayer()
        home.fillColor = UIColor.systemGray4.cgColor
        home.path = UIBezierPath(
            roundedRect: CGRect(x: (w - 28) / 2, y: h - 7, width: 28, height: 3),
            cornerRadius: 1.5
        ).cgPath
        iPhoneView.layer.addSublayer(home)

        buildNFCSignalArcs()

        contentView.addSubview(iPhoneView)
    }

    /// Upward-radiating NFC arc waves anchored to the iPhone top edge.
    /// Because they live on iPhoneView.layer they move with the phone animation automatically.
    /// The arcs fan above the top edge (y < 0 in iPhone-local coords), unambiguously marking
    /// the NFC sweet spot at the very top of the device.
    private func buildNFCSignalArcs() {
        let center = CGPoint(x: Self.iPhoneSize.width / 2, y: 0)
        // clockwise: true from π→0 traces the TOP semicircle (left → up → right) in UIKit coords.
        let radii: [CGFloat] = [7, 12, 17]
        for radius in radii {
            let arc = CAShapeLayer()
            arc.fillColor   = UIColor.clear.cgColor
            arc.strokeColor = UIColor.systemBlue.withAlphaComponent(0.70).cgColor
            arc.lineWidth   = 1.2
            arc.lineCap     = .round
            arc.opacity     = 0
            arc.path = UIBezierPath(
                arcCenter: center,
                radius: radius,
                startAngle: .pi,
                endAngle: 0,
                clockwise: true
            ).cgPath
            iPhoneView.layer.addSublayer(arc)
            nfcSignalLayers.append(arc)
        }
    }

    private func buildRipples() {
        let count = variant == .compact ? 2 : 3
        for i in 0..<count {
            let radius = CGFloat(i + 1) * 13
            let arc = CAShapeLayer()
            arc.fillColor   = UIColor.clear.cgColor
            arc.strokeColor = UIColor.systemBlue.withAlphaComponent(0.45).cgColor
            arc.lineWidth   = 1.5
            arc.opacity     = 0
            // Full circle radiating from chip centre
            arc.path = UIBezierPath(
                arcCenter: Self.chipCenter, radius: radius,
                startAngle: 0, endAngle: .pi * 2, clockwise: true
            ).cgPath
            contentView.layer.addSublayer(arc)
            rippleLayers.append(arc)
        }
    }

    private func buildSuccessLayers() {
        // Green ring around chip symbol
        successRingLayer.fillColor   = UIColor.clear.cgColor
        successRingLayer.strokeColor = UIColor.systemGreen.cgColor
        successRingLayer.lineWidth   = 2
        successRingLayer.opacity     = 0
        successRingLayer.path = UIBezierPath(
            arcCenter: Self.chipCenter, radius: 15,
            startAngle: 0, endAngle: .pi * 2, clockwise: true
        ).cgPath
        contentView.layer.addSublayer(successRingLayer)

        // Checkmark centred on chip symbol
        successCheckLayer.fillColor   = UIColor.clear.cgColor
        successCheckLayer.strokeColor = UIColor.systemGreen.cgColor
        successCheckLayer.lineWidth   = 2
        successCheckLayer.lineCap     = .round
        successCheckLayer.lineJoin    = .round
        successCheckLayer.opacity     = 0
        let check = UIBezierPath()
        let c = Self.chipCenter
        check.move(to:    CGPoint(x: c.x - 6,  y: c.y))
        check.addLine(to: CGPoint(x: c.x - 2,  y: c.y + 4))
        check.addLine(to: CGPoint(x: c.x + 6,  y: c.y - 5))
        successCheckLayer.path = check.cgPath
        contentView.layer.addSublayer(successCheckLayer)
    }

    private func buildSweepArrow() {
        let cfg = UIImage.SymbolConfiguration(pointSize: 13, weight: .medium)
        sweepArrowView.image        = UIImage(systemName: "arrow.left.and.right",
                                              withConfiguration: cfg)
        sweepArrowView.tintColor    = UIColor.systemBlue.withAlphaComponent(0.65)
        sweepArrowView.contentMode  = .scaleAspectFit
        sweepArrowView.layer.opacity = 0

        // Position below iPhone at contact
        let arrowY = Self.iPhoneContactCenterY + Self.iPhoneSize.height / 2 + 13
        sweepArrowView.frame = CGRect(x: 0, y: 0, width: 36, height: 18)
        sweepArrowView.center = CGPoint(x: Self.naturalSize.width / 2, y: arrowY)
        contentView.addSubview(sweepArrowView)
    }

    // MARK: - Layout

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 1, bounds.height > 1 else { return }

        let scale = min(bounds.width  / Self.naturalSize.width,
                        bounds.height / Self.naturalSize.height)

        contentView.bounds    = CGRect(origin: .zero, size: Self.naturalSize)
        contentView.transform = CGAffineTransform(scaleX: scale, y: scale)
        contentView.center    = CGPoint(x: bounds.midX, y: bounds.midY)

        if isAnimating && !isFrozen { restartAnimation() }
    }

    // MARK: - Public API

    func startAnimating() {
        isAnimating = true
        isFrozen    = false
        resetToRestState()
        restartAnimation()
    }

    func stopAnimating() {
        isAnimating = false
        isFrozen    = false
        removeAllLayerAnimations()
        resetToRestState()
    }

    /// Freezes the diagram at the contact position and shows the success state.
    /// Call this when the NFC chip session begins — tells the user their position is correct.
    func freezeAtContact() {
        isFrozen = true
        removeAllLayerAnimations()
        iPhoneView.center = CGPoint(x: Self.naturalSize.width / 2,
                                    y: Self.iPhoneContactCenterY)
        // Show success state persistently (no loop)
        successRingLayer.opacity  = 1
        successCheckLayer.opacity = 1
        let pop = CAKeyframeAnimation(keyPath: "transform.scale")
        pop.values   = [0.7, 1.15, 1.0]
        pop.keyTimes = [0, 0.6, 1.0]
        pop.duration = 0.35
        successRingLayer.add(pop, forKey: "ringPop")
    }

    // MARK: - Animation

    private func restartAnimation() {
        removeAllLayerAnimations()
        guard !isFrozen else { return }

        // ─────────────────────────────────────────────────────────────────────
        // Total loop: 3.0 s
        //
        // Phase          Time (s)    keyTime
        // ─────────────────────────────────────
        // Hold at rest   0.0–0.2     0.000–0.067
        // Approach       0.2–0.7     0.067–0.233
        // Pulse          0.7–1.0     0.233–0.333
        // Sweep          1.0–2.0     0.333–0.667
        // Success        2.0–2.2     0.667–0.733
        // Hold success   2.2–2.6     0.733–0.867
        // Return         2.6–2.8     0.867–0.933
        // Hold at rest   2.8–3.0     0.933–1.000
        // ─────────────────────────────────────

        let total: Double = 3.0
        let rest    = Self.iPhoneRestCenterY
        let contact = Self.iPhoneContactCenterY
        let cx      = Self.naturalSize.width / 2

        // ── iPhone Y ──────────────────────────────────────────────────────────
        let yAnim = CAKeyframeAnimation(keyPath: "position.y")
        yAnim.values   = [rest,  rest,  contact, contact, rest,  rest ]
        yAnim.keyTimes = [0,     0.067, 0.233,   0.867,   0.933, 1.0  ]
        yAnim.timingFunctions = [
            CAMediaTimingFunction(name: .linear),
            CAMediaTimingFunction(name: .easeInEaseOut),
            CAMediaTimingFunction(name: .linear),
            CAMediaTimingFunction(name: .easeIn),
            CAMediaTimingFunction(name: .linear)
        ]
        yAnim.duration              = total
        yAnim.repeatCount           = .infinity
        yAnim.isRemovedOnCompletion = false
        iPhoneView.layer.add(yAnim, forKey: "phoneY")

        // ── iPhone X (sweep ±10pt during sweep phase) ─────────────────────────
        let xAnim = CAKeyframeAnimation(keyPath: "position.x")
        xAnim.values   = [cx,     cx,     cx,     cx+10, cx-10, cx,     cx,     cx    ]
        xAnim.keyTimes = [0,      0.233,  0.333,  0.444, 0.556, 0.667,  0.867,  1.0   ]
        xAnim.timingFunctions = [
            CAMediaTimingFunction(name: .linear),
            CAMediaTimingFunction(name: .linear),
            CAMediaTimingFunction(name: .easeInEaseOut),
            CAMediaTimingFunction(name: .easeInEaseOut),
            CAMediaTimingFunction(name: .easeInEaseOut),
            CAMediaTimingFunction(name: .linear),
            CAMediaTimingFunction(name: .linear)
        ]
        xAnim.duration              = total
        xAnim.repeatCount           = .infinity
        xAnim.isRemovedOnCompletion = false
        iPhoneView.layer.add(xAnim, forKey: "phoneX")

        // ── NFC signal arcs (staggered fade-in as phone approaches, hold during contact) ──
        // Smallest arc is most opaque — creates a gradient-density feel like real NFC field.
        let arcOpacities: [Float] = [0.70, 0.50, 0.35]
        for (i, arc) in nfcSignalLayers.enumerated() {
            let fadeInStart  = 0.220 + Double(i) * 0.050
            let fadeInEnd    = fadeInStart + 0.040
            let fadeOutStart = 0.850
            let fadeOutEnd   = 0.900
            let opAnim = CAKeyframeAnimation(keyPath: "opacity")
            opAnim.keyTimes = [0,
                               NSNumber(value: fadeInStart),
                               NSNumber(value: fadeInEnd),
                               NSNumber(value: fadeOutStart),
                               NSNumber(value: fadeOutEnd),
                               1.0]
            opAnim.values   = [0, 0, arcOpacities[i], arcOpacities[i], 0, 0]
            opAnim.duration              = total
            opAnim.repeatCount           = .infinity
            opAnim.isRemovedOnCompletion = false
            arc.add(opAnim, forKey: "nfcArcOpacity")
        }

        // ── Ripples (fire at contact, staggered) ──────────────────────────────
        for (i, ripple) in rippleLayers.enumerated() {
            let delay      = Double(i) * 0.18
            let start      = (0.7 + delay) / total
            let end        = min((0.7 + delay + 0.42) / total, 0.65)
            let opAnim     = CAKeyframeAnimation(keyPath: "opacity")
            opAnim.keyTimes = [0,
                               NSNumber(value: max(0, start - 0.005)),
                               NSNumber(value: start),
                               NSNumber(value: end),
                               1.0]
            opAnim.values   = [0, 0, 0.5, 0, 0]
            opAnim.duration              = total
            opAnim.repeatCount           = .infinity
            opAnim.isRemovedOnCompletion = false
            ripple.add(opAnim, forKey: "rippleOpacity")
        }

        // ── Sweep arrow (visible during sweep phase) ──────────────────────────
        let arrowAnim = CAKeyframeAnimation(keyPath: "opacity")
        arrowAnim.keyTimes = [0,     0.328, 0.383, 0.617, 0.667, 1.0 ]
        arrowAnim.values   = [0,     0,     0.8,   0.8,   0,     0   ]
        arrowAnim.duration              = total
        arrowAnim.repeatCount           = .infinity
        arrowAnim.isRemovedOnCompletion = false
        sweepArrowView.layer.add(arrowAnim, forKey: "arrowOpacity")

        // ── Success ring (fades in at t=2.0, holds, then fades) ───────────────
        let ringAnim = CAKeyframeAnimation(keyPath: "opacity")
        ringAnim.keyTimes = [0,     0.662, 0.700, 0.867, 0.900, 1.0 ]
        ringAnim.values   = [0,     0,     1.0,   1.0,   0,     0   ]
        ringAnim.duration              = total
        ringAnim.repeatCount           = .infinity
        ringAnim.isRemovedOnCompletion = false
        successRingLayer.add(ringAnim, forKey: "ringOpacity")

        // ── Success checkmark (slight delay after ring) ────────────────────────
        let checkAnim = CAKeyframeAnimation(keyPath: "opacity")
        checkAnim.keyTimes = [0,     0.683, 0.717, 0.867, 0.900, 1.0 ]
        checkAnim.values   = [0,     0,     1.0,   1.0,   0,     0   ]
        checkAnim.duration              = total
        checkAnim.repeatCount           = .infinity
        checkAnim.isRemovedOnCompletion = false
        successCheckLayer.add(checkAnim, forKey: "checkOpacity")
    }

    // MARK: - Helpers

    private func removeAllLayerAnimations() {
        iPhoneView.layer.removeAllAnimations()
        rippleLayers.forEach { $0.removeAllAnimations(); $0.opacity = 0 }
        nfcSignalLayers.forEach { $0.removeAllAnimations(); $0.opacity = 0 }
        sweepArrowView.layer.removeAllAnimations()
        sweepArrowView.layer.opacity = 0
        successRingLayer.removeAllAnimations()
        successRingLayer.opacity  = 0
        successCheckLayer.removeAllAnimations()
        successCheckLayer.opacity = 0
    }

    private func resetToRestState() {
        iPhoneView.center = CGPoint(x: Self.naturalSize.width / 2,
                                    y: Self.iPhoneRestCenterY)
    }
}
