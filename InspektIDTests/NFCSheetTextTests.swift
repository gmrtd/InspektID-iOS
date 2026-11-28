//
//  NFCSheetTextTests.swift
//  InspektIDTests
//

import Testing
import Foundation
import GmrtdKit
@testable import InspektID

struct NFCSheetTextTests {

    @Test func promptMatchesTheOnScreenPositioningInstruction() {
        #expect(NFCReadViewController.nfcSheetText(for: .holdNearReader) == NFCReadViewController.positioningInstruction)
    }

    @Test func failureShowsTheSameTitleAsTheInAppErrorPanel() {
        let errors: [MRTDReadError] = [
            .notDetected(underlying: "x"),
            .interrupted(underlying: "x"),
            .unsupported(underlying: "x"),
            .accessDenied(underlying: "x"),
            .credentialNotUsable(underlying: "x"),
            .notAuthentic(underlying: "x", summary: nil),
            .invalidAAChallenge,
            .summaryDecodingFailed(underlying: "x"),
        ]
        for error in errors {
            #expect(NFCReadViewController.nfcSheetText(for: .readFailed(error)) == error.title)
        }
    }

    @Test func otherMessagesKeepGmrtdKitsDefaults() {
        #expect(NFCReadViewController.nfcSheetText(for: .status(.pace)) == nil)
        #expect(NFCReadViewController.nfcSheetText(for: .cancelled) == nil)
        #expect(NFCReadViewController.nfcSheetText(for: .noTagFound) == nil)
    }
}
