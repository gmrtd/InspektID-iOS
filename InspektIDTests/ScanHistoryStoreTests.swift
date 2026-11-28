//
//  ScanHistoryStoreTests.swift
//  InspektIDTests
//

import Foundation
import Testing
@testable import InspektID

struct ScanHistoryStoreTests {

    private let directory: URL
    private let fileURL: URL

    init() throws {
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("ScanHistoryStoreTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        fileURL = directory.appendingPathComponent("scan_history.json")
    }

    private func item(_ name: String, at date: Date, cbor: Data? = Data([0xA0])) -> ScanHistoryItem {
        ScanHistoryItem(id: UUID(), scannedAt: date, cborData: cbor,
                        displayName: name, documentNumber: "N\(name)", issuingState: "FRA")
    }

    private func cleanUp() { try? FileManager.default.removeItem(at: directory) }

    @Test func startsEmptyWithoutAFile() {
        defer { cleanUp() }
        let store = ScanHistoryStore(fileURL: fileURL)
        store.load()
        #expect(store.all().isEmpty)
    }

    @Test func persistsItemsAcrossInstancesNewestFirst() {
        defer { cleanUp() }
        let store = ScanHistoryStore(fileURL: fileURL)
        let old = item("Old", at: Date(timeIntervalSince1970: 1_000))
        let new = item("New", at: Date(timeIntervalSince1970: 2_000))
        store.append(old)
        store.append(new)

        let reloaded = ScanHistoryStore(fileURL: fileURL)
        reloaded.load()
        #expect(reloaded.all().map(\.id) == [new.id, old.id])
        #expect(reloaded.all().first?.cborData == Data([0xA0]))
    }

    @Test func deletesOneItemAndAllItems() {
        defer { cleanUp() }
        let store = ScanHistoryStore(fileURL: fileURL)
        let a = item("A", at: Date(timeIntervalSince1970: 1_000))
        let b = item("B", at: Date(timeIntervalSince1970: 2_000))
        store.append(a)
        store.append(b)

        store.delete(id: a.id)
        let afterDelete = ScanHistoryStore(fileURL: fileURL)
        afterDelete.load()
        #expect(afterDelete.all().map(\.id) == [b.id])

        store.deleteAll()
        let afterDeleteAll = ScanHistoryStore(fileURL: fileURL)
        afterDeleteAll.load()
        #expect(afterDeleteAll.all().isEmpty)
    }

    @Test func treatsACorruptFileAsEmptyHistory() throws {
        defer { cleanUp() }
        try Data("{ not json".utf8).write(to: fileURL)
        let store = ScanHistoryStore(fileURL: fileURL)
        store.load()
        #expect(store.all().isEmpty)
    }

    @Test func loadsHistorySavedBeforeNewerFieldsExisted() throws {
        defer { cleanUp() }
        // No aaChallenge, isSample or isImported: written by an older version of the app.
        let id = UUID()
        let legacy = """
        [{"id":"\(id.uuidString)","scannedAt":0,"cborData":"oA==",
          "displayName":"Old Scan","documentNumber":"123","issuingState":"FRA"}]
        """
        try Data(legacy.utf8).write(to: fileURL)

        let store = ScanHistoryStore(fileURL: fileURL)
        store.load()
        let loaded = try #require(store.all().first)
        #expect(loaded.id == id)
        #expect(loaded.displayName == "Old Scan")
        #expect(loaded.cborData == Data([0xA0]))
        #expect(loaded.aaChallenge == nil)
        #expect(!loaded.isSample)
        #expect(!loaded.isImported)
    }
}
