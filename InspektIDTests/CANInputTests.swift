//
//  CANInputTests.swift
//  InspektIDTests
//

import Foundation
import Testing
@testable import InspektID

struct CANInputTests {

    @Test func acceptsOnlyAsciiDigits() {
        for c in "0123456789" { #expect(CANInput.isDigit(c)) }
        // Other Unicode digits and numerals: Arabic-Indic, full-width, Devanagari,
        // vulgar fraction, Roman numeral, superscript, keycap.
        for c: Character in ["٣", "３", "७", "½", "Ⅷ", "²", "1\u{20E3}", "a", " ", "-"] {
            #expect(!CANInput.isDigit(c), "\(c) should be rejected")
        }
    }

    @Test func sanitizedKeepsAsciiDigitsUpToSixAndDropsTheRest() {
        #expect(CANInput.sanitized("123456") == "123456")
        #expect(CANInput.sanitized("123 456") == "123456")
        #expect(CANInput.sanitized("1234567") == "123456")
        #expect(CANInput.sanitized("١٢٣123") == "123")
        #expect(CANInput.sanitized("１２３４５６") == "")
        #expect(CANInput.sanitized("") == "")
    }

    @Test func allowsTypingAndDeletingDigitsWithinSix() {
        #expect(CANInput.allowsEdit(current: "", range: NSRange(location: 0, length: 0), replacement: "1"))
        #expect(CANInput.allowsEdit(current: "12345", range: NSRange(location: 5, length: 0), replacement: "6"))
        #expect(!CANInput.allowsEdit(current: "123456", range: NSRange(location: 6, length: 0), replacement: "7"))
        // Deleting.
        #expect(CANInput.allowsEdit(current: "123456", range: NSRange(location: 5, length: 1), replacement: ""))
        // Replacing a selection.
        #expect(CANInput.allowsEdit(current: "123456", range: NSRange(location: 0, length: 6), replacement: "654321"))
    }

    @Test func rejectsNonAsciiDigitsAndOverlongPastes() {
        let start = NSRange(location: 0, length: 0)
        #expect(!CANInput.allowsEdit(current: "", range: start, replacement: "٣"))
        #expect(!CANInput.allowsEdit(current: "", range: start, replacement: "１２３４５６"))
        #expect(!CANInput.allowsEdit(current: "", range: start, replacement: "123 456"))
        #expect(!CANInput.allowsEdit(current: "", range: start, replacement: "1234567"))
        #expect(CANInput.allowsEdit(current: "", range: start, replacement: "123456"))
    }
}
