//
//  MRZLocatorTests.swift
//  InspektIDTests
//

import Testing
import GmrtdKit

// Serialized: concurrent calls into the gmrtd Go library from multiple threads
// crash the Go runtime (see InspektIDTests.swift).
@Suite(.serialized)
struct MRZLocatorTests {
    // ICAO 9303 Part 3 worked example (Anna Maria Eriksson) — known-valid TD3 MRZ/check digits.
    static let td3Line1 = "P<UTOERIKSSON<<ANNA<MARIA<<<<<<<<<<<<<<<<<<<"
    static let td3Line2 = "L898902C36UTO7408122F1204159ZE184226B<<<<<10"

    @Test func locatesTD3AcrossExactLines() {
        let result = locateMRZ(in: [Self.td3Line1, Self.td3Line2])
        #expect(result.mrz == Self.td3Line1 + Self.td3Line2)
        #expect(result.matchedIndices == [0, 1])
    }

    @Test func locatesTD3AmongNoiseLines() {
        let result = locateMRZ(in: ["SOME HEADER", Self.td3Line1, Self.td3Line2, "FOOTER TEXT"])
        #expect(result.mrz == Self.td3Line1 + Self.td3Line2)
        #expect(result.matchedIndices == [1, 2])
        #expect(result.potentialIndices.contains(1) && result.potentialIndices.contains(2))
    }

    @Test func returnsNilMrzWhenNoValidMatch() {
        let result = locateMRZ(in: ["not an mrz", "definitely not"])
        #expect(result.mrz == nil)
        #expect(result.matchedIndices.isEmpty)
    }

    @Test func rejectsLineWithMultiByteNoiseCharacter() {
        // Å is multi-byte in UTF-8; padding to match Character count but not byte count
        // must be rejected rather than mis-length-matched.
        let noisyLine1 = String(Self.td3Line1.dropLast()) + "Å"
        let result = locateMRZ(in: [noisyLine1, Self.td3Line2])
        #expect(result.mrz == nil)
    }
}
