//
//  TemporaryFilesTests.swift
//  InspektIDTests
//

import Foundation
import Testing
@testable import InspektID

/// Version 1.3.1 and earlier wrote share-sheet copies to tmp/<UUID>/ and never deleted them.
struct TemporaryFilesTests {

    private let directory: URL
    private let fm = FileManager.default

    init() throws {
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("TemporaryFilesTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    private func cleanUp() { try? fm.removeItem(at: directory) }

    private func makeFolder(_ name: String = UUID().uuidString, files: [String]) throws -> URL {
        let folder = directory.appendingPathComponent(name, isDirectory: true)
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        for file in files {
            try Data([0xA0]).write(to: folder.appendingPathComponent(file))
        }
        return folder
    }

    private func exists(_ url: URL) -> Bool { fm.fileExists(atPath: url.path) }

    @Test(arguments: ["UTO-L898902C3.gmrtd", "document.gmrtd", "DG1.bin", "gmrtd-verifiable-doc.cbor"])
    func removesCopiesFromEarlierVersions(filename: String) throws {
        defer { cleanUp() }
        let folder = try makeFolder(files: [filename])
        TemporaryFiles.removeLegacyExports(in: directory)
        #expect(!exists(folder))
    }

    @Test func leavesEverythingElseAlone() throws {
        defer { cleanUp() }
        let kept = [
            try makeFolder("Exports", files: ["document.gmrtd"]),
            try makeFolder("id.inspekt.ios-Inbox", files: ["document.gmrtd"]),
            try makeFolder(files: ["photo.jpg"]),
            try makeFolder(files: ["document.gmrtd", "photo.jpg"]),
            try makeFolder(files: []),
        ]
        let looseFile = directory.appendingPathComponent(UUID().uuidString)
        try Data([0xA0]).write(to: looseFile)

        TemporaryFiles.removeLegacyExports(in: directory)

        for folder in kept { #expect(exists(folder), "\(folder.lastPathComponent)") }
        #expect(exists(looseFile))
    }

    @Test func toleratesAMissingDirectory() {
        cleanUp()
        TemporaryFiles.removeLegacyExports(in: directory)
        #expect(!exists(directory))
    }
}
