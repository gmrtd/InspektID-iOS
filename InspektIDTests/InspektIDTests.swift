//
//  InspektIDTests.swift
//  InspektIDTests
//
//  Created by Oscar Sanderson on 11/3/25.
//

import Testing
import Foundation
import GmrtdKit
@testable import InspektID

// Serialized: concurrent calls into the gmrtd Go library from multiple threads
// crash the Go runtime ("fatal error: bulkBarrierPreWrite: unaligned arguments"),
// which Swift Testing's default parallel execution triggers.
@Suite(.serialized)
struct InspektIDTests {

    @Test func example() async throws {
        // Write your test here and use APIs like `#expect(...)` to check expected conditions.
    }

    @Test func scanHistoryItemExtractsFieldsFromSampleDocumentSummary() throws {
        let sample = try SampleDocument.load()
        let cbor = try #require(sample.cborData)
        let summary = try #require(sample.summary)

        let chip = ChipData(cborData: cbor, summary: summary, isSample: true)
        let item = ScanHistoryItem.make(from: chip)

        #expect(item.displayName != "Unknown")
        #expect(!item.documentNumber.isEmpty)
        #expect(!item.issuingState.isEmpty)
        #expect(item.cborData == cbor)
        #expect(item.isSample)
    }

    // Mirrors AppCoordinator.importDocument: a `.gmrtd` file's bytes are exactly a
    // document's exported CBOR, re-verified via DocumentJsonRegenerator with no AA
    // challenge (an imported file has no live NFC session to bind one to).
    @Test func importedDocumentRoundTripsThroughRegenerateAndHistoryItem() throws {
        let sample = try SampleDocument.load()
        let cbor = try #require(sample.cborData)

        let regenerated = try DocumentJsonRegenerator.regenerate(fromCbor: cbor, aaChallenge: nil).get()
        let importedChip = ChipData(cborData: cbor,
                                     summary: regenerated.summary,
                                     aaChallenge: nil,
                                     isSample: false,
                                     isImported: true)
        let importedItem = ScanHistoryItem.make(from: importedChip)

        let directChip = ChipData(cborData: cbor, summary: try #require(sample.summary), isSample: true)
        let directItem = ScanHistoryItem.make(from: directChip)

        #expect(importedItem.displayName == directItem.displayName)
        #expect(importedItem.documentNumber == directItem.documentNumber)
        #expect(importedItem.issuingState == directItem.issuingState)
        #expect(importedItem.cborData == cbor)
        #expect(!importedItem.isSample)
        #expect(importedItem.isImported)
    }

}
