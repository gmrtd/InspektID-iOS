//
//  MRZOverlayView.swift
//  InspektID
//
//  Created by Oscar Sanderson on 8/9/25.
//

import UIKit

final class MRZOverlayView: UIView {
    // All recognized text boxes (in view coordinates)
    var recognizedBoxes: [CGRect] = [] { didSet { setNeedsDisplay() } }
    // Boxes that look like MRZ by line length (subset of recognized)
    var potentialMRZBoxes: [CGRect] = [] { didSet { setNeedsDisplay() } }
    // Positive MRZ (per-line boxes) when checksum-verified
    var validMRZBoxes: [CGRect] = [] { didSet { setNeedsDisplay() } }

    /// Instruction text shown below the guide frame. Update per scan state.
    var guideText: String = "Place the bottom of your passport face-up in the frame" {
        didSet { setNeedsDisplay() }
    }

    /// When true, draws a full-green guide frame + checkmark to confirm successful scan.
    var showSuccessOverlay: Bool = false { didSet { setNeedsDisplay() } }

    override func draw(_ rect: CGRect) {
        super.draw(rect)
        guard let ctx = UIGraphicsGetCurrentContext() else { return }

        let inset: CGFloat = 24
        let guide = rect.insetBy(dx: inset, dy: rect.height * 0.20)

        if showSuccessOverlay {
            drawSuccessState(ctx: ctx, guide: guide)
        } else {
            drawScanningState(ctx: ctx, guide: guide)
        }

        // Guide label — always drawn
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.preferredFont(forTextStyle: .callout),
            .foregroundColor: UIColor.white
        ]
        let s = NSAttributedString(string: guideText, attributes: attrs)
        let size = s.size()
        let point = CGPoint(x: (rect.width - size.width) / 2, y: guide.maxY + 8)
        s.draw(at: point)
    }

    // MARK: - Scanning state

    private func drawScanningState(ctx: CGContext, guide: CGRect) {
        // Guide frame — subtle green outline
        ctx.setLineWidth(2)
        UIColor.systemGreen.withAlphaComponent(0.35).setStroke()
        UIBezierPath(roundedRect: guide, cornerRadius: 8).stroke()

        // Potential MRZ — neutral white outline only (not warning-coloured)
        // Gives subtle feedback that lines are being evaluated without alarming the user.
        ctx.setLineWidth(1.5)
        UIColor.white.withAlphaComponent(0.45).setStroke()
        for b in potentialMRZBoxes { UIBezierPath(rect: b).stroke() }

        // Valid MRZ — green thick stroke + light fill
        if !validMRZBoxes.isEmpty {
            ctx.setLineWidth(3)
            let fill = UIColor.systemGreen.withAlphaComponent(0.15)
            let stroke = UIColor.systemGreen
            for b in validMRZBoxes {
                stroke.setStroke()
                fill.setFill()
                let p = UIBezierPath(rect: b)
                p.fill()
                p.stroke()
            }
        }

        // Note: yellow recognizedBoxes rendering removed — provides no user-actionable
        // information and creates visual noise that confuses the scanning state signal.
    }

    // MARK: - Success state

    private func drawSuccessState(ctx: CGContext, guide: CGRect) {
        // Solid green guide frame
        ctx.setLineWidth(3)
        UIColor.systemGreen.setStroke()
        UIColor.systemGreen.withAlphaComponent(0.12).setFill()
        let path = UIBezierPath(roundedRect: guide, cornerRadius: 8)
        path.fill()
        path.stroke()

        // Checkmark centred in the guide frame
        let symbolConfig = UIImage.SymbolConfiguration(pointSize: 52, weight: .bold)
        let checkmark = UIImage(systemName: "checkmark.circle.fill", withConfiguration: symbolConfig)?
            .withTintColor(.systemGreen, renderingMode: .alwaysOriginal)
        if let img = checkmark {
            let imgSize = img.size
            let origin = CGPoint(
                x: guide.midX - imgSize.width / 2,
                y: guide.midY - imgSize.height / 2
            )
            img.draw(at: origin)
        }
    }
}
