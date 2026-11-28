//
//  DocumentImport.swift
//  InspektID
//

import Foundation
import GmrtdKit

/// Reading an imported `.gmrtd` file, and the messages shown when an import fails.
/// The file comes from outside the app, so its size is checked before it's loaded.
enum DocumentImport {
    /// gmrtd rejects documents over 8 MiB anyway.
    static let maxFileSize = 8 * 1024 * 1024

    struct FileTooLarge: Error {}

    enum Failure {
        case unreadableFile(Error)
        case verification(DocumentJsonRegenerationError)
    }

    /// `LSSupportsOpeningDocumentsInPlace` means incoming URLs may point at the file's
    /// original location (e.g. iCloud Drive) rather than an auto-copied sandbox file, so
    /// reads must be security-scoped and coordinated rather than a plain `Data(contentsOf:)`.
    static func readFile(at url: URL) throws -> Data {
        let accessedScope = url.startAccessingSecurityScopedResource()
        defer { if accessedScope { url.stopAccessingSecurityScopedResource() } }

        var coordinatorError: NSError?
        var result: Result<Data, Error>?
        NSFileCoordinator().coordinate(readingItemAt: url, error: &coordinatorError) { coordinatedURL in
            result = Result {
                // Check before loading a large file into memory.
                if let size = try? coordinatedURL.resourceValues(forKeys: [.fileSizeKey]).fileSize,
                   size > maxFileSize {
                    throw FileTooLarge()
                }
                return try Data(contentsOf: coordinatedURL)
            }
        }
        if let coordinatorError { throw coordinatorError }
        guard let result else { throw CocoaError(.fileReadUnknown) }
        return try result.get()
    }

    static func message(forReadError error: Error) -> String {
        if error is FileTooLarge {
            return "This file is too large to be an exported document."
        }
        return message(for: .unreadableFile(error))
    }

    static func message(for failure: Failure) -> String {
        switch failure {
        case let .unreadableFile(underlying):
            return "Couldn't read the selected file. \(underlying.localizedDescription)"
        case .verification(.missingCbor):
            return "This file doesn't contain a verifiable document."
        case .verification(.verifierUnavailable):
            return "This document could not be verified."
        case let .verification(.verificationFailed(underlying)):
            return "This document could not be verified. \(underlying.localizedDescription)"
        case .verification(.invalidUtf8):
            return "This file doesn't look like a valid Inspekt.ID document."
        case .verification(.summaryDecodingFailed):
            return "This document could not be verified."
        }
    }
}
