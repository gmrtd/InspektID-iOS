//
//  MRZOCRService.swift
//  InspektID
//
//  Created by Oscar Sanderson on 8/9/25.
//

import CoreVideo
import ImageIO

enum MRZOCRServiceError: Error {
    case parseFailed(reason: String)
}

protocol MRZOCRService {
    func processImage(_ cgImage: CGImage,
                      completion: @escaping (Result<MRZScanResult, MRZOCRServiceError>) -> Void)

    // Orientation-aware live OCR
    func processFrame(_ pixelBuffer: CVPixelBuffer,
                      orientation: CGImagePropertyOrientation,
                      completion: @escaping (Result<MRZScanResult, MRZOCRServiceError>) -> Void)
}
