//
//  DateOfBirthDisplayTests.swift
//  InspektIDTests
//

import Testing
import Foundation
import GmrtdKit
@testable import InspektID

struct DateOfBirthDisplayTests {

    private func identitySection(_ identityJson: String) throws -> PassportSection? {
        let json = #"{"dataTrusted":true,"chipAuthenticity":0,"identityAttributes":\#(identityJson)}"#
        let summary = try DocumentSummary(jsonData: Data(json.utf8))
        return Icao9303Sections.summaryFromDocumentSummary(summary).first { $0.title == "Identity" }
    }

    private func identityRows(_ identityJson: String) throws -> [String: String] {
        var rows: [String: String] = [:]
        for row in try identitySection(identityJson)?.rows ?? [] {
            if case let .keyValue(key, value) = row.kind { rows[key] = value }
        }
        return rows
    }

    // gmrtd 1.6.0 expands a Singapore passport's MRZ-only DOB using the NRIC, so the summary
    // shows the full date and a single age rather than "25 or 125".
    @Test func sgPassportNricDobShowsFullDateAndSingleAge() throws {
        let rows = try identityRows(#"{"dateOfBirth":"19640812","dateOfBirthSource":"DG1_MRZ_SG_NRIC","dateOfBirthMrzRaw":"640812","age":62}"#)
        #expect(rows["Age"] == "62")
        #expect(rows["Date of Birth"] == formatDate("19640812"))
    }

    @Test func sgPassportNricDobNotesWhereTheYearCameFrom() throws {
        let sg = try identitySection(#"{"dateOfBirth":"19640812","dateOfBirthSource":"DG1_MRZ_SG_NRIC","age":62}"#)
        #expect(sg?.footer?.contains("NRIC") == true)

        let dg11 = try identitySection(#"{"dateOfBirth":"19640812","dateOfBirthSource":"DG11","age":62}"#)
        #expect(dg11?.footer == nil)
        let mrz = try identitySection(#"{"dateOfBirth":"010615","dateOfBirthSource":"DG1_MRZ","possibleAges":[25,125]}"#)
        #expect(mrz?.footer == nil)
    }

    @Test func mrzOnlyDobStillShowsPossibleAges() throws {
        let rows = try identityRows(#"{"dateOfBirth":"010615","dateOfBirthSource":"DG1_MRZ","possibleAges":[25,125]}"#)
        #expect(rows["Age"] == "25 or 125")
    }
}
