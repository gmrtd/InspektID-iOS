//
//  VisionMRZOCRService.swift
//  InspektID
//
//  Created by Oscar Sanderson on 8/9/25.
//

import Foundation
import Vision
import CoreVideo
import ImageIO

import GmrtdKit

final class VisionMRZOCRService: MRZOCRService {
    private let queue = DispatchQueue(label: "mrz.ocr.queue")

    func processImage(_ cgImage: CGImage,
                      completion: @escaping (Result<MRZScanResult, MRZOCRServiceError>) -> Void) {
        let req = makeRequest(completion)
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        queue.async { try? handler.perform([req]) }
    }

    func processFrame(_ pixelBuffer: CVPixelBuffer,
                      orientation: CGImagePropertyOrientation,
                      completion: @escaping (Result<MRZScanResult, MRZOCRServiceError>) -> Void) {
        let req = makeRequest(completion)
        // `orientation` is deliberately not passed to Vision: recognition of the MRZ
        // worked better in testing without it.
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, options: [:])
        queue.async { try? handler.perform([req]) }
    }

    private func makeRequest(_ completion: @escaping (Result<MRZScanResult, MRZOCRServiceError>) -> Void)
    -> VNRecognizeTextRequest {
        let request = VNRecognizeTextRequest { request, error in
            if let error = error {
                completion(.failure(.parseFailed(reason: error.localizedDescription))); return
            }
            let obs = (request.results as? [VNRecognizedTextObservation]) ?? []

            var recognized: [RecognizedLine] = []
            recognized.reserveCapacity(obs.count)
            for o in obs {
                guard let best = o.topCandidates(1).first?.string else { continue }
                let text = best.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
                guard !text.isEmpty else { continue }
                recognized.append(RecognizedLine(text: text, bbox: o.boundingBox)) // normalized [0,1], origin BL
            }
            
            // attempt to locate the MRZ among the recognized lines
            let result = GmrtdKit.locateMRZ(in: recognized.map(\.text))

            completion(.success(MRZScanResult(
                mrzString: result.mrz,
                recognized: recognized,
                potentialMRZIndices: result.potentialIndices,
                validMRZIndices: result.matchedIndices,
                candidatesTried: result.candidatesTried
            )))
        }
        
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        request.recognitionLanguages = ["en-US"]

        return request
    }
}
