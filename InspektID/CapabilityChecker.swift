//
//  CapabilityChecker.swift
//  InspektID
//
//  Created by Oscar Sanderson on 8/9/25.
//

import AVFoundation
#if canImport(CoreNFC)
import CoreNFC
#endif

enum CapabilityChecker {
    static func cameraStatus() -> AVAuthorizationStatus {
        AVCaptureDevice.authorizationStatus(for: .video)
    }
    static func cameraAvailable() -> Bool {
        AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) != nil
    }
    static func nfcAvailable() -> Bool {
        #if canImport(CoreNFC)
        return NFCTagReaderSession.readingAvailable
        #else
        return false
        #endif
    }
}
