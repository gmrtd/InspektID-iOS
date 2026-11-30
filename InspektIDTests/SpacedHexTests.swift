//
//  SpacedHexTests.swift
//  InspektIDTests
//

import Foundation
import Testing
@testable import InspektID

struct SpacedHexTests {

    @Test func formatsBytesAsUpperCaseHexSeparatedBySpaces() {
        #expect(Data([0x0A, 0x1B, 0xFF, 0x00]).spacedHex == "0A 1B FF 00")
        #expect(Data([0x7F]).spacedHex == "7F")
        #expect(Data().spacedHex == "")
    }

    @Test func formatsADataGroupHashFromBase64() {
        // How the Data Group Hashes rows display a hash from the summary.
        let hash = Data([0xDE, 0xAD, 0xBE, 0xEF]).base64EncodedString()
        #expect(Data(base64Encoded: hash)?.spacedHex == "DE AD BE EF")
    }
}
