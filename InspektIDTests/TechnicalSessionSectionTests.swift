//
//  TechnicalSessionSectionTests.swift
//  InspektIDTests
//

import Testing
import Foundation
import GmrtdKit
@testable import InspektID

struct TechnicalSessionSectionTests {

    private func summary(_ json: String) throws -> DocumentSummary {
        try DocumentSummary(jsonData: Data(json.utf8))
    }

    private func technical(_ sessionJson: String) throws -> JSON {
        try JSON.parse(Data(#"{"session":\#(sessionJson)}"#.utf8))
    }

    private func rows(_ section: PassportSection?) -> [String: String] {
        var out: [String: String] = [:]
        for row in section?.rows ?? [] {
            if case let .keyValue(key, value) = row.kind { out[key] = value }
        }
        return out
    }

    // gmrtd no longer carries session.summary in the technical JSON, so the Session section
    // must come from the DocumentSummary.
    @Test func sessionSectionIsBuiltFromTheSummary() throws {
        let s = try summary(#"{"dataTrusted":true,"chipAuthenticity":2,"ldsVersion":"0107","unicodeVersion":"040000"}"#)
        let sections = Icao9303Sections.technicalFromJson(try technical("{}"), summary: s)

        let session = rows(sections.first { $0.title == "Session" })
        #expect(session["Data Trusted"] == "✅ Yes")
        #expect(session["Chip Authenticity"] == "✅ CA")
        #expect(session["LDS Version"] == "0107")
        #expect(session["Unicode Version"] == "040000")
    }

    // Consistent with the Summary tab's "Original Chip Not Confirmed" (e.g. an imported French ID
    // card that performed CA, or one that performed PACE-CAM).
    @Test func untrustedSourceWithRecordedChipAuthReadsNotConfirmed() throws {
        let s = try summary(#"{"dataTrusted":true,"chipAuthenticity":0}"#)

        let imported = Icao9303Sections.technicalFromJson(try technical(
            #"{"paceCamResult":{"success":true},"offline":{"trustedSource":false}}"#), summary: s)
        #expect(rows(imported.first { $0.title == "Session" })["Chip Authenticity"] == "⚠️ Original Chip Not Confirmed")

        // nothing recorded, or a trusted source: the plain status
        let none = Icao9303Sections.technicalFromJson(try technical(#"{"offline":{"trustedSource":false}}"#), summary: s)
        #expect(rows(none.first { $0.title == "Session" })["Chip Authenticity"] == "⚠️ Clone Protection Not Available")
        let trusted = Icao9303Sections.technicalFromJson(try technical(
            #"{"chipAuthResult":{"success":true},"offline":{"trustedSource":true}}"#), summary: s)
        #expect(rows(trusted.first { $0.title == "Session" })["Chip Authenticity"] == "⚠️ Clone Protection Not Available")
    }

    @Test func noSummaryNoSessionSection() throws {
        let sections = Icao9303Sections.technicalFromJson(try technical("{}"))
        #expect(!sections.contains { $0.title == "Session" })
    }

    @Test func chipAuthenticationEvidenceFromATrustedScan() throws {
        let sections = Icao9303Sections.technicalFromJson(try technical(
            #"{"chipAuthResult":{"success":true},"activeAuthResult":{"success":false},"offline":{"trustedSource":true,"aaChallengeBound":false}}"#))

        let section = sections.first { $0.title == "Chip Authentication" }
        let r = rows(section)
        #expect(r["Chip Authentication (CA)"] == "✅ Succeeded")
        #expect(r["Active Authentication (AA)"] == "❌ Failed")
        #expect(r["PACE-CAM"] == nil)
        #expect(r["Evidence Source"] == "Trusted (scanned by this app)")
        #expect(r["AA Challenge Bound"] == nil)
        #expect(section?.footer == nil)
    }

    // e.g. an imported French ID card: CA succeeded, but can't count towards Chip Authenticity
    @Test func chipAuthenticationEvidenceFromAnUntrustedSourceExplainsItDoesntCount() throws {
        let sections = Icao9303Sections.technicalFromJson(try technical(
            #"{"chipAuthResult":{"success":true},"offline":{"trustedSource":false,"aaChallengeBound":true}}"#))

        let section = sections.first { $0.title == "Chip Authentication" }
        let r = rows(section)
        #expect(r["Evidence Source"] == "Untrusted (e.g. imported)")
        #expect(r["AA Challenge Bound"] == "✅ Yes")
        #expect(section?.footer?.contains("don't count") == true)
    }

    @Test func noEvidenceNoChipAuthenticationSection() throws {
        let sections = Icao9303Sections.technicalFromJson(try technical("{}"))
        #expect(!sections.contains { $0.title == "Chip Authentication" })
    }

    // End to end: the sample document's regenerated summary fills the Session section.
    @Test func sampleDocumentTechnicalViewHasSessionSection() throws {
        let sample = try SampleDocument.load()
        let regenerated = try DocumentJsonRegenerator.regenerate(fromCbor: try #require(sample.cborData), aaChallenge: sample.aaChallenge).get()
        let json = try JSON.parse(Data(regenerated.technicalJson.utf8))

        let session = rows(Icao9303Sections.technicalFromJson(json, summary: regenerated.summary).first { $0.title == "Session" })
        #expect(session["Data Trusted"] == "❌ No") // the sample's DGs don't match its EF.SOD
        #expect(session["Chip Authenticity"] != nil)
    }
}
