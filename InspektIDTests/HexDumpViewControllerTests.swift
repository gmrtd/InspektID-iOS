//
//  HexDumpViewControllerTests.swift
//  InspektIDTests
//

import Testing
import Foundation
import GmrtdKit
@testable import InspektID

// Deliberately tests HexDumpViewController.buildLines(from:) directly rather than
// instantiating the view controller: spinning up its Auto Layout stack requires the
// main thread, and hopping to the main actor in the same run as gmrtd's cgo calls
// reliably reproduces the known Go-runtime concurrency crash (see
// GmrtdKitTests' own stress test / project memory on that issue). Testing the pure
// formatting function sidesteps that fragility while still covering real logic.
@Suite(.serialized)
struct HexDumpViewControllerTests {

    // Walks a technical-view section tree, following `.link` rows into their nested
    // `.sections` details (e.g. DG14's per-item screens), and collects every
    // `.hexDump` detail found at any depth, tagged with the row title that pushes it.
    private func collectHexDumps(from sections: [PassportSection]) -> [(title: String, data: Data)] {
        var found: [(title: String, data: Data)] = []
        for section in sections {
            for row in section.rows {
                guard case let .link(title, _, detail) = row.kind else { continue }
                switch detail {
                case let .hexDump(_, data):
                    found.append((title, data))
                case let .sections(_, nested):
                    found.append(contentsOf: collectHexDumps(from: nested))
                default:
                    break
                }
            }
        }
        return found
    }

    private func assertFormatsCorrectly(_ data: Data) {
        #expect(!data.isEmpty)

        let lines = HexDumpViewController.buildLines(from: data)
        #expect(lines.count == (data.count + 15) / 16)

        guard let firstLine = lines.first else { return }
        // 8 hex offset digits for row 0, then hex byte columns and an ASCII gutter.
        #expect(firstLine.hasPrefix(String(format: "%08X", 0)))
        #expect(firstLine.count > 8)

        // Every line is padded to the same width, including a short final row.
        #expect(Set(lines.map(\.count)).count == 1)
    }

    // No gmrtd/SampleDocument involvement — purely exercises the line-formatting logic
    // against synthetic bytes, so it isn't affected by gmrtd's Go-runtime flakiness.
    @Test func buildLinesFormatsFixedWidthRowsWithPadding() {
        let data = Data((0..<40).map { UInt8($0) }) // 40 bytes -> rows of 16, 16, 8
        let lines = HexDumpViewController.buildLines(from: data)
        #expect(lines.count == 3)
        #expect(lines[0].hasPrefix("00000000"))
        #expect(lines[1].hasPrefix("00000010"))
        #expect(lines[2].hasPrefix("00000020"))
        // The short final row is space-padded to the same total width as full rows.
        #expect(Set(lines.map(\.count)).count == 1)

        let printable = Data([0x41, 0x42, 0x00, 0x43]) // "AB", a control byte, "C"
        let printableLines = HexDumpViewController.buildLines(from: printable)
        #expect(printableLines[0].hasSuffix("AB.C"))

        #expect(HexDumpViewController.buildLines(from: Data()).isEmpty)
    }

    @Test func technicalViewExposesRawFileDataLinksForDataGroups() throws {
        let sample = try SampleDocument.load()
        let cbor = try #require(sample.cborData)
        let aaChallenge = sample.aaChallenge

        let regenerated = try DocumentJsonRegenerator.regenerate(fromCbor: cbor, aaChallenge: aaChallenge).get()
        let json = try JSON.parse(try #require(regenerated.technicalJson.data(using: .utf8)))
        let sections = Icao9303Sections.technicalFromJson(json)

        let hexDumps = collectHexDumps(from: sections)
        let rawFileDataDumps = hexDumps.filter { $0.title == "Raw File Data" }

        // The sample document is expected to carry at least DG1 (MRZ) and DG2 (photo),
        // each of which should now surface a "Raw File Data" hex-viewer link.
        #expect(rawFileDataDumps.count >= 2)

        for dump in hexDumps {
            assertFormatsCorrectly(dump.data)
        }
    }

    // DG13's "Content" and DG15's "Subject Public Key Info" used to push a flat
    // monoKeyValue hex string; they should now push the real hex/ASCII viewer instead.
    @Test func subFieldByteLinksUseHexViewerNotFlatHexString() throws {
        let sample = try SampleDocument.load()
        let cbor = try #require(sample.cborData)
        let aaChallenge = sample.aaChallenge

        let regenerated = try DocumentJsonRegenerator.regenerate(fromCbor: cbor, aaChallenge: aaChallenge).get()
        let json = try JSON.parse(try #require(regenerated.technicalJson.data(using: .utf8)))
        let sections = Icao9303Sections.technicalFromJson(json)

        for section in sections where section.title == "DG15 — Active Authentication Public Key" {
            for row in section.rows {
                guard case let .link(title, _, detail) = row.kind, title == "Subject Public Key Info" else { continue }
                guard case let .hexDump(_, data) = detail else {
                    Issue.record("DG15 Subject Public Key Info should push .hexDump, not .sections")
                    continue
                }
                assertFormatsCorrectly(data)
            }
        }
    }
}
