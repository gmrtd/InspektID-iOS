//
//  AnalyticsErrorDetailTests.swift
//  InspektIDTests
//

import Testing
@testable import InspektID

struct AnalyticsErrorDetailTests {

    @Test func removesHexAndDatesButKeepsStatusWords() {
        let detail = NFCReadViewController.analyticsErrorDetail(
            "Parse DG(fileId:1) error: Remaining-data (5f1f2c4c898902c3) dob 740812 sw 6985")
        #expect(!detail.contains("5f1f2c4c898902c3"))
        #expect(!detail.contains("740812"))
        #expect(detail.contains("6985"))
        #expect(detail.contains("fileId:1"))
    }

    @Test func truncatesAndHandlesMissingText() {
        #expect(NFCReadViewController.analyticsErrorDetail(nil) == "none")
        #expect(NFCReadViewController.analyticsErrorDetail("") == "none")
        #expect(NFCReadViewController.analyticsErrorDetail(String(repeating: "x", count: 300)).count == 100)
    }
}
