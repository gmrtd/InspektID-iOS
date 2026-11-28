//
//  MRZScanGeometryTests.swift
//  InspektIDTests
//

import AVFoundation
import CoreGraphics
import ImageIO
import Testing
@testable import InspektID

struct MRZScanGeometryTests {

    private let box = CGRect(x: 0.1, y: 0.2, width: 0.3, height: 0.4)

    private func expectClose(_ a: CGRect, _ b: CGRect, sourceLocation: SourceLocation = #_sourceLocation) {
        let e: CGFloat = 1e-9
        #expect(abs(a.minX - b.minX) < e && abs(a.minY - b.minY) < e
                && abs(a.width - b.width) < e && abs(a.height - b.height) < e,
                "\(a) != \(b)", sourceLocation: sourceLocation)
    }

    @Test func mapsEachVideoOrientation() {
        let cases: [(AVCaptureVideoOrientation, CGFloat, CGImagePropertyOrientation)] = [
            (.portrait, 90, .right),
            (.portraitUpsideDown, 270, .left),
            (.landscapeRight, 0, .up),
            (.landscapeLeft, 180, .down),
        ]
        for (video, angle, exif) in cases {
            #expect(MRZScanGeometry.rotationAngle(for: video) == angle)
            #expect(MRZScanGeometry.exifOrientation(from: video) == exif)
        }
    }

    @Test func portraitFlipsTheYAxis() {
        expectClose(MRZScanGeometry.rotateNormalizedRect(box, for: .right),
                    CGRect(x: 0.1, y: 0.4, width: 0.3, height: 0.4))
    }

    @Test func portraitUpsideDownAlsoMirrorsX() {
        expectClose(MRZScanGeometry.rotateNormalizedRect(box, for: .left),
                    CGRect(x: 0.6, y: 0.4, width: 0.3, height: 0.4))
    }

    @Test func landscapeSwapsTheAxes() {
        expectClose(MRZScanGeometry.rotateNormalizedRect(box, for: .up),
                    CGRect(x: 0.2, y: 0.6, width: 0.4, height: 0.3))
        expectClose(MRZScanGeometry.rotateNormalizedRect(box, for: .down),
                    CGRect(x: 0.4, y: 0.1, width: 0.4, height: 0.3))
    }

    @Test func otherOrientationsAreTreatedAsPortrait() {
        expectClose(MRZScanGeometry.rotateNormalizedRect(box, for: .upMirrored),
                    MRZScanGeometry.rotateNormalizedRect(box, for: .right))
    }

    @Test func keepsBoxesInsideTheUnitSquare() {
        let unit = CGRect(x: 0, y: 0, width: 1, height: 1)
        let boxes = [box, unit, CGRect(x: 0, y: 0, width: 0.5, height: 0.1),
                     CGRect(x: 0.9, y: 0.95, width: 0.1, height: 0.05)]
        for b in boxes {
            for o: CGImagePropertyOrientation in [.right, .left, .up, .down] {
                let r = MRZScanGeometry.rotateNormalizedRect(b, for: o)
                #expect(unit.insetBy(dx: -1e-9, dy: -1e-9).contains(r), "\(b) \(o) → \(r)")
                #expect(abs(r.width * r.height - b.width * b.height) < 1e-9)
            }
        }
    }
}
