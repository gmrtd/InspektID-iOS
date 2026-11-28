//
//  PassiveAuthSectionsTests.swift
//  InspektIDTests
//

import Testing
import Foundation
import GmrtdKit
@testable import InspektID

struct PassiveAuthSectionsTests {

    private func summary(_ json: String) throws -> DocumentSummary {
        try DocumentSummary(jsonData: Data(json.utf8))
    }

    private func linkTitles(_ section: PassportSection) -> [String] {
        section.rows.compactMap { row in
            if case let .link(title, _, _) = row.kind { return title }
            return nil
        }
    }

    @Test func verifiedChainIsListedAsTrusted() throws {
        let s = try summary(#"""
            {"dataTrusted":true,"chipAuthenticity":0,"passiveAuth":{"status":"VERIFIED","sod":{"verified":true,"chain":[
              {"role":"DOCUMENT_SIGNER","subject":"CN=DS 1,O=Gov,C=FR","country":"FR","expired":true,"fingerprintSha256":"AB"},
              {"role":"CSCA","subject":"CN=CSCA France,C=FR","country":"FR","fingerprintSha256":"CD","ca":true}]}}}
            """#)
        let pa = try #require(s.passiveAuth)

        #expect(passiveAuthExplanation(pa, dataTrusted: true).tone == .success)

        let sections = passiveAuthSections(pa, dataTrusted: true)
        #expect(sections.count == 2)
        #expect(linkTitles(sections[1]) == ["Document Signer", "Country Signing CA (CSCA)"])

        guard case let .link(_, subtitle, .keyValues(_, items)) = sections[1].rows[0].kind else {
            Issue.record("expected a certificate link row")
            return
        }
        #expect(subtitle == "DS 1 · FR · Expired")
        #expect(items.contains { $0.0 == "SHA-256 Fingerprint" && $0.1 == "AB" })
    }

    // A failed chain only holds chip-supplied certificates: never present them as trusted.
    @Test func unverifiedChainIsLabelledUnverified() throws {
        let s = try summary(#"""
            {"dataTrusted":false,"chipAuthenticity":0,"passiveAuth":{"status":"FAILED","error":"signature mismatch",
             "sod":{"verified":false,"chain":[{"role":"DOCUMENT_SIGNER","subject":"CN=DS 1,C=FR"}]}}}
            """#)
        let pa = try #require(s.passiveAuth)

        #expect(passiveAuthExplanation(pa, dataTrusted: false).tone == .failure)

        let sections = passiveAuthSections(pa, dataTrusted: false)
        #expect(sections[0].rows.contains { row in
            if case let .longText(title, text) = row.kind { return title == "Reason" && text == "signature mismatch" }
            return false
        })
        #expect(linkTitles(sections[1]) == ["Document Signer (unverified)"])
        #expect(sections[1].footer?.hasPrefix("Unverified") == true)
    }

    @Test func notPerformedIsNotShownAsFailure() throws {
        let pa = try #require(try summary(#"{"dataTrusted":false,"chipAuthenticity":0,"passiveAuth":{"status":"NOT_PERFORMED"}}"#).passiveAuth)
        #expect(passiveAuthExplanation(pa, dataTrusted: false).tone == .unknown)
        #expect(passiveAuthSections(pa, dataTrusted: false).count == 1)
    }

    // dataTrusted stays the authority for the verdict.
    @Test func verifiedStatusWithoutTrustedDataIsAFailure() throws {
        let pa = try #require(try summary(#"{"dataTrusted":false,"chipAuthenticity":0,"passiveAuth":{"status":"VERIFIED"}}"#).passiveAuth)
        #expect(passiveAuthExplanation(pa, dataTrusted: false).tone == .failure)
    }

    @Test func securitySectionLinksToPassiveAuthDetailForTheSampleDocument() throws {
        let sample = try SampleDocument.load()
        let summary = try #require(sample.summary)
        #expect(summary.passiveAuth != nil)

        let security = try #require(Icao9303Sections.summaryFromDocumentSummary(summary).first { $0.title == "Security" })
        #expect(security.rows.contains { row in
            if case .status(_, _, _, .sections(let title, _)?) = row.kind { return title == "Passive Authentication" }
            return false
        })
    }

    @Test func commonNameFallsBackToTheWholeSubject() {
        #expect(commonName(of: "CN=Doc Signer,O=Gov,C=FR") == "Doc Signer")
        #expect(commonName(of: "O=Gov, CN=Doc Signer") == "Doc Signer")
        #expect(commonName(of: "O=Gov,C=FR") == "O=Gov,C=FR")
        #expect(commonName(of: nil) == nil)
    }
}
