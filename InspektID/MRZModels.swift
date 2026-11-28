//
//  MRZModels.swift
//  InspektID
//
//  Created by Oscar Sanderson on 8/9/25.
//

import CoreGraphics
import Foundation

// Vision text line + normalized bounding box (Vision space: origin bottom-left, [0,1])
struct RecognizedLine {
    let text: String
    let bbox: CGRect
}

// What the scanner returns to drive NFC + UI
struct MRZScanResult {
    // Full MRZ as a single string (non-nil when valid MRZ is detected)
    let mrzString: String?

    // All recognized lines (text + normalized bboxes)
    let recognized: [RecognizedLine]
    // Indices into `recognized` that look like MRZ by length
    let potentialMRZIndices: [Int]
    // Indices into `recognized` that are part of the valid MRZ
    let validMRZIndices: [Int]
    // Number of GmrtdMobileNewPasswordMrz calls made before (and including) the valid MRZ
    let candidatesTried: Int
}
