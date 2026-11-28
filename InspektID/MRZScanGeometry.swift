//
//  MRZScanGeometry.swift
//  InspektID
//

import AVFoundation
import CoreGraphics
import ImageIO

/// Orientation and coordinate conversions for the MRZ camera screen.
enum MRZScanGeometry {

    /// Rotation for the capture connections, so the preview and the frames match the UI.
    static func rotationAngle(for orientation: AVCaptureVideoOrientation) -> CGFloat {
        switch orientation {
        case .portrait:           return 90
        case .portraitUpsideDown: return 270
        case .landscapeRight:     return 0
        case .landscapeLeft:      return 180
        @unknown default:         return 90
        }
    }

    static func exifOrientation(from videoOrientation: AVCaptureVideoOrientation) -> CGImagePropertyOrientation {
        switch videoOrientation {
        case .portrait:            return .right
        case .portraitUpsideDown:  return .left
        case .landscapeRight:      return .up
        case .landscapeLeft:       return .down
        @unknown default:          return .right
        }
    }

    /// Rotates Vision's normalized bounding box (origin bottom-left) into portrait-upright
    /// normalized space (origin top-left), ready for `layerRectConverted(fromMetadataOutputRect:)`.
    static func rotateNormalizedRect(_ r: CGRect, for orientation: CGImagePropertyOrientation) -> CGRect {
        let x = r.origin.x
        let y = r.origin.y
        let w = r.width
        let h = r.height
        switch orientation {
        case .right: // portrait
            return CGRect(x: x, y: 1 - y - h, width: w, height: h)
        case .left: // portrait upside-down
            return CGRect(x: 1 - x - w, y: 1 - y - h, width: w, height: h)
        case .up: // landscapeRight: swap axes
            return CGRect(x: y, y: 1 - x - w, width: h, height: w)
        case .down: // landscapeLeft: swap axes and rotate 180°
            return CGRect(x: 1 - y - h, y: x, width: h, height: w)
        default:
            return CGRect(x: x, y: 1 - y - h, width: w, height: h)
        }
    }
}
