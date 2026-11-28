//
//  ChipAuthWordingTests.swift
//  InspektIDTests
//

import Testing
import Foundation
import GmrtdKit
@testable import InspektID

struct ChipAuthWordingTests {

    private func chipRowTitle(_ summaryJson: String, unconfirmedChipAuth: String?) throws -> String? {
        let summary = try DocumentSummary(jsonData: Data(summaryJson.utf8))
        let security = Icao9303Sections.summaryFromDocumentSummary(summary, unconfirmedChipAuth: unconfirmedChipAuth)
            .first { $0.title == "Security" }
        return security?.rows.compactMap { row -> String? in
            if case let .status(title, _, false, _) = row.kind { return title }
            return nil
        }.last
    }

    private func technical(_ sessionJson: String) throws -> JSON {
        try JSON.parse(Data(#"{"session":\#(sessionJson)}"#.utf8))
    }

    // An imported file whose chip was authenticated when scanned must not read as having no
    // clone protection: the check happened, it just can't be confirmed from the file.
    @Test func untrustedDocumentWithRecordedChipAuthIsNotConfirmedRatherThanUnavailable() throws {
        let title = try chipRowTitle(#"{"dataTrusted":true,"chipAuthenticity":0}"#, unconfirmedChipAuth: "Chip Authentication (CA)")
        #expect(title == "Original Chip Not Confirmed")
        #expect(unconfirmedChipAuthExplanation("Chip Authentication (CA)").detail.contains("Chip Authentication (CA)"))
    }

    @Test func noRecordedChipAuthStillReadsUnavailable() throws {
        #expect(try chipRowTitle(#"{"dataTrusted":true,"chipAuthenticity":0}"#, unconfirmedChipAuth: nil) == "Clone Protection Not Available")
    }

    // A confirmed status always wins (e.g. AA bound to a challenge on an untrusted source).
    @Test func confirmedStatusIgnoresUnconfirmedMethod() throws {
        #expect(try chipRowTitle(#"{"dataTrusted":true,"chipAuthenticity":3}"#, unconfirmedChipAuth: "Chip Authentication (CA)") == "Original Chip")
    }

    @Test func performedChipAuthMethodReadsRecordedSessionResults() throws {
        #expect(Icao9303Sections.performedChipAuthMethod(try technical(#"{"chipAuthResult":{"success":true}}"#)) == "Chip Authentication (CA)")
        #expect(Icao9303Sections.performedChipAuthMethod(try technical(#"{"paceCamResult":{"success":true},"chipAuthResult":{"success":true}}"#)) == "PACE-CAM")
        #expect(Icao9303Sections.performedChipAuthMethod(try technical(#"{"activeAuthResult":{"success":true}}"#)) == "Active Authentication (AA)")
        #expect(Icao9303Sections.performedChipAuthMethod(try technical(#"{"chipAuthResult":{"success":false}}"#)) == nil)
        #expect(Icao9303Sections.performedChipAuthMethod(try technical(#"{}"#)) == nil)
    }

    // A chip that attempts chip authentication and fails (e.g. a clone without the private
    // key) must read as a failure, not as a document without anti-cloning protection.
    @Test func failedChipAuthReadsAsFailure() throws {
        let summary = try DocumentSummary(jsonData: Data(#"{"dataTrusted":true,"chipAuthenticity":0}"#.utf8))
        let security = try #require(Icao9303Sections.summaryFromDocumentSummary(
            summary, failedChipAuth: "Active Authentication (AA)").first { $0.title == "Security" })
        let statuses = security.rows.compactMap { row -> (String, SecurityTone)? in
            if case let .status(title, tone, _, _) = row.kind { return (title, tone) }
            return nil
        }
        #expect(statuses.last?.0 == "Chip Authentication Failed")
        #expect(statuses.last?.1 == .failure)
        #expect(statuses.first?.0 == "Verification Failed")
    }

    @Test func failedChipAuthWinsOverUnconfirmed() throws {
        let summary = try DocumentSummary(jsonData: Data(#"{"dataTrusted":true,"chipAuthenticity":0}"#.utf8))
        let security = try #require(Icao9303Sections.summaryFromDocumentSummary(
            summary, failedChipAuth: "PACE-CAM", unconfirmedChipAuth: "PACE-CAM").first { $0.title == "Security" })
        let last = security.rows.compactMap { row -> String? in
            if case let .status(title, _, false, _) = row.kind { return title }
            return nil
        }.last
        #expect(last == "Chip Authentication Failed")
    }

    @Test func failedChipAuthMethodOnlyWhenNothingSucceeded() throws {
        #expect(Icao9303Sections.failedChipAuthMethod(try technical(#"{"activeAuthResult":{"success":false}}"#)) == "Active Authentication (AA)")
        #expect(Icao9303Sections.failedChipAuthMethod(try technical(#"{"chipAuthResult":{"success":false}}"#)) == "Chip Authentication (CA)")
        // AA failed but CA succeeded: the chip is authenticated, so this isn't a failure.
        #expect(Icao9303Sections.failedChipAuthMethod(try technical(#"{"activeAuthResult":{"success":false},"chipAuthResult":{"success":true}}"#)) == nil)
        #expect(Icao9303Sections.failedChipAuthMethod(try technical(#"{}"#)) == nil)
    }
}
