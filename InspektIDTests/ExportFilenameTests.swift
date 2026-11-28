//
//  ExportFilenameTests.swift
//  InspektIDTests
//

import Foundation
import Testing
@testable import InspektID

struct ExportFilenameTests {

    private func filename(_ country: String?, _ number: String?) -> String {
        DocumentViewerViewController.exportFilename(issuingCountry: country, documentNumber: number)
    }

    @Test func usesCountryAndDocumentNumber() {
        #expect(filename("FRA", "X4RTBPFW4") == "FRA-X4RTBPFW4.gmrtd")
    }

    @Test func fallsBackWhenEitherPartIsMissing() {
        #expect(filename(nil, "123") == "document.gmrtd")
        #expect(filename("FRA", nil) == "document.gmrtd")
        #expect(filename("", "123") == "document.gmrtd")
        #expect(filename("FRA", "") == "document.gmrtd")
    }

    @Test func replacesPathAndSpecialCharacters() {
        let name = filename("../..", "a/b\\c:d\u{0}e f.g")
        #expect(name == "------a-b-c-d-e-f-g.gmrtd")
        #expect(!name.contains("/"))
        #expect(!name.contains(".."))
        // A file name, not a path: it stays inside the export directory.
        let dir = URL(fileURLWithPath: "/tmp/export", isDirectory: true)
        #expect(dir.appendingPathComponent(name).deletingLastPathComponent().path == dir.path)
    }

    @Test func keepsNonAsciiLettersAndDigits() {
        #expect(filename("Österreich", "Ä12") == "Österreich-Ä12.gmrtd")
    }

    @Test func capsLongValuesWithinTheFileSystemLimit() {
        let name = filename(String(repeating: "𝐀", count: 500), String(repeating: "9", count: 500))
        #expect(name.utf8.count <= 255)
        #expect(name.hasSuffix(".gmrtd"))
    }
}
