//
//  DocumentImportTests.swift
//  InspektIDTests
//

import Foundation
import GmrtdKit
import Testing
@testable import InspektID

struct DocumentImportTests {

    private func temporaryFile(size: Int? = nil, contents: Data? = nil) throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("DocumentImportTests-\(UUID().uuidString).gmrtd")
        try (contents ?? Data()).write(to: url)
        if let size {
            // Sparse: sets the file size without writing the bytes.
            let handle = try FileHandle(forWritingTo: url)
            try handle.truncate(atOffset: UInt64(size))
            try handle.close()
        }
        return url
    }

    @Test func readsAFileWithinTheLimit() throws {
        let bytes = Data([0xA1, 0x01, 0x02])
        let url = try temporaryFile(contents: bytes)
        defer { try? FileManager.default.removeItem(at: url) }
        #expect(try DocumentImport.readFile(at: url) == bytes)
    }

    @Test func readsAFileExactlyAtTheLimit() throws {
        let url = try temporaryFile(size: DocumentImport.maxFileSize)
        defer { try? FileManager.default.removeItem(at: url) }
        #expect(try DocumentImport.readFile(at: url).count == DocumentImport.maxFileSize)
    }

    @Test func rejectsAFileOverTheLimitBeforeLoadingIt() throws {
        let url = try temporaryFile(size: DocumentImport.maxFileSize + 1)
        defer { try? FileManager.default.removeItem(at: url) }
        #expect(throws: DocumentImport.FileTooLarge.self) {
            try DocumentImport.readFile(at: url)
        }
        #expect(DocumentImport.message(forReadError: DocumentImport.FileTooLarge())
                == "This file is too large to be an exported document.")
    }

    @Test func reportsAMissingFileAsUnreadable() {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("DocumentImportTests-missing-\(UUID().uuidString).gmrtd")
        #expect(throws: (any Error).self) {
            try DocumentImport.readFile(at: url)
        }
        do {
            _ = try DocumentImport.readFile(at: url)
        } catch {
            #expect(DocumentImport.message(forReadError: error).hasPrefix("Couldn't read the selected file."))
        }
    }

    @Test func explainsEachVerificationFailure() {
        struct Underlying: LocalizedError { var errorDescription: String? { "bad signature" } }
        let cases: [(DocumentJsonRegenerationError, String)] = [
            (.missingCbor, "This file doesn't contain a verifiable document."),
            (.verifierUnavailable, "This document could not be verified."),
            (.verificationFailed(underlying: Underlying()), "This document could not be verified. bad signature"),
            (.invalidUtf8, "This file doesn't look like a valid Inspekt.ID document."),
            (.summaryDecodingFailed(underlying: Underlying()), "This document could not be verified."),
        ]
        for (error, expected) in cases {
            #expect(DocumentImport.message(for: .verification(error)) == expected)
        }
    }

    @Test func rejectsAFileThatIsNotADocument() throws {
        let url = try temporaryFile(contents: Data("not a document".utf8))
        defer { try? FileManager.default.removeItem(at: url) }
        let data = try DocumentImport.readFile(at: url)
        let result = DocumentJsonRegenerator.regenerate(fromCbor: data, aaChallenge: nil, trustedSource: false)
        guard case .failure = result else {
            Issue.record("A non-document file should not verify")
            return
        }
    }
}
