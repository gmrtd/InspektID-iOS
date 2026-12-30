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

    @Test func compromisedKeyIsExplainedWithItsSource() throws {
        let s = try summary(#"""
            {"dataTrusted":false,"chipAuthenticity":0,"passiveAuth":{"status":"FAILED","error":"certificate compromised",
             "sod":{"verified":true,"chain":[{"role":"DOCUMENT_SIGNER","subject":"CN=DS 1,C=UT","fingerprintSha256":"AB"}]},
             "compromisedKeyCheck":{"status":"COMPROMISED","listUpdated":"2026-12-30","matches":[
               {"status":"COMPROMISED","matchedBy":"publicKey","fingerprintSha256":"AB","entry":{"country":"UT",
                "issuer":"CN=CSCA Utopia,C=UT","serialNumber":"01","summary":"Private key published",
                "sources":[{"name":"A Researcher","url":"https://example.org/keys","published":"2026-12-28"}],
                "verification":[{"check":"issuerSignature","result":"confirmed","detail":"Signed by the CSCA"}]}}]}}}
            """#)
        let pa = try #require(s.passiveAuth)

        let explanation = passiveAuthExplanation(pa, dataTrusted: false)
        #expect(explanation.tone == .failure)
        #expect(explanation.title == "Signing Key Compromised")

        let section = try #require(passiveAuthSections(pa, dataTrusted: false).first { $0.title == "Compromised Key Check" })
        guard case let .link(title, subtitle, .keyValues(_, items)) = section.rows[0].kind else {
            Issue.record("expected a compromised key link row")
            return
        }
        #expect(title == "Compromised Key")
        #expect(subtitle == "Private key published")
        #expect(items.map { "\($0.0): \($0.1)" } == [
            "Reason: Private key published",
            "Matched By: Public key",
            "Certificate SHA-256: AB",
            "Listed Issuer: CN=CSCA Utopia,C=UT",
            "Listed Serial Number: 01",
            "Source: A Researcher",
            "Source Link: https://example.org/keys",
            "Published: 2026-12-28",
            "Checked by gmrtd: Signed by the CSCA",
            "List Updated: 2026-12-30",
        ])

        let security = try #require(Icao9303Sections.summaryFromDocumentSummary(s).first { $0.title == "Security" })
        guard case let .status(verdict, tone, _, _) = security.rows[0].kind else {
            Issue.record("expected the overall verdict row")
            return
        }
        #expect(verdict == "Verification Failed")
        #expect(tone == .failure)
    }

    // A weak key that isn't listed has no entry to describe it.
    @Test func unlistedWeakKeyIsExplained() throws {
        let pa = try #require(try summary(#"""
            {"dataTrusted":false,"chipAuthenticity":0,"passiveAuth":{"status":"FAILED","error":"certificate compromised",
             "sod":{"verified":true,"chain":[{"role":"DOCUMENT_SIGNER","subject":"CN=DS 1,C=UT","fingerprintSha256":"AB"}]},
             "compromisedKeyCheck":{"status":"COMPROMISED","listUpdated":"2026-12-30","matches":[{"status":"COMPROMISED","matchedBy":"closePrimes","fingerprintSha256":"AB"}]}}}
            """#).passiveAuth)
        let section = try #require(passiveAuthSections(pa, dataTrusted: false).first { $0.title == "Compromised Key Check" })
        guard case let .link(_, subtitle, .keyValues(_, items)) = section.rows[0].kind else {
            Issue.record("expected a compromised key link row")
            return
        }
        #expect(subtitle?.contains("close together") == true)
        #expect(items.map(\.0) == ["Reason", "Matched By", "Certificate SHA-256"])
    }

    // Only possible if the app allowed compromised keys, which leaves dataTrusted true.
    @Test func compromisedKeyIsNeverShownAsVerified() throws {
        let pa = try #require(try summary(#"""
            {"dataTrusted":true,"chipAuthenticity":0,"passiveAuth":{"status":"VERIFIED","error":"certificate compromised",
             "sod":{"verified":true,"chain":[{"role":"DOCUMENT_SIGNER","subject":"CN=DS 1,C=UT","fingerprintSha256":"AB"}]},
             "compromisedKeyCheck":{"status":"COMPROMISED","listUpdated":"2026-12-30","matches":[{"status":"COMPROMISED","matchedBy":"closePrimes","fingerprintSha256":"AB"}]}}}
            """#).passiveAuth)
        #expect(passiveAuthExplanation(pa, dataTrusted: true).tone == .failure)
    }

    @Test func possibleMatchDoesNotChangeTheVerdict() throws {
        let pa = try #require(try summary(#"""
            {"dataTrusted":true,"chipAuthenticity":0,"passiveAuth":{"status":"VERIFIED","compromisedKeyCheck":{"status":"POSSIBLE_MATCH",
             "matches":[{"status":"POSSIBLE_MATCH","matchedBy":"countryAndSerial","entry":{"summary":"Private key published"}}]}}}
            """#).passiveAuth)
        #expect(passiveAuthExplanation(pa, dataTrusted: true).tone == .success)
        let section = try #require(passiveAuthSections(pa, dataTrusted: true).first { $0.title == "Compromised Key Check" })
        #expect(linkTitles(section) == ["Possible Match"])
        #expect(section.footer?.contains("coincidence") == true)
    }

    @Test func nothingIsShownWhenNoKeyMatched() throws {
        let pa = try #require(try summary(#"{"dataTrusted":true,"chipAuthenticity":0,"passiveAuth":{"status":"VERIFIED","compromisedKeyCheck":{"status":"NOT_LISTED","listUpdated":"2026-12-30"}}}"#).passiveAuth)
        #expect(passiveAuthExplanation(pa, dataTrusted: true).tone == .success)
        #expect(passiveAuthSections(pa, dataTrusted: true).count == 1)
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
