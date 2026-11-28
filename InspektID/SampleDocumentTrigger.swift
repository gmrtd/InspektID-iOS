//
//  SampleDocumentTrigger.swift
//  InspektID
//

import Foundation

/// Detects the special MRZ that, when scanned, loads `GmrtdMobileNewSampleDocument()`
/// instead of starting a real NFC read — lets reviewers/testers see the full document
/// UI without a physical biometric document.
enum SampleDocumentTrigger {
    /// Custom TD3 MRZ, constructed (not a real document). Only the document number,
    /// date of birth, and expiry date (each with its own valid check digit, per
    /// `matches(_:)` below) need to match a scan — the rest of the string, including
    /// the overall composite check digit, is not required to be well-formed.
    ///   - Issuing state UTO — ICAO's reserved fictitious "Utopia" test country code.
    ///   - Surname SAMPLE, given name DOCUMENT — reads clearly as a test document
    ///     anywhere the name is shown (history list, passport viewer title).
    ///   - Document number 347679346, DOB 999999 (sentinel), expiry 999999 (sentinel).
    static let mrz = "P<UTOSAMPLE<<DOCUMENT<<<<<<<<<<<<<<<<<<<<<<<3476793461UTO9999998<9999998<<<<<<<<<<<<<<01"

    // TD3 line 2 (chars 44-87 of the concatenated 88-char MRZ) field ranges, each
    // including its own check digit, since those are the only fields checked below.
    private static let documentNumberRange = 44..<54
    private static let dateOfBirthRange = 57..<64
    private static let expiryDateRange = 65..<72

    /// Matches on document number, date of birth, and expiry date only (each including
    /// its check digit) rather than the full MRZ string. MRZ OCR is noisy — names,
    /// filler characters, and unchecked digits are the fields most likely to be
    /// misread, while these three are exactly what NFC/BAC verification relies on,
    /// so requiring only these to match is both sufficient to identify the trigger
    /// and robust to OCR noise elsewhere in the string.
    static func matches(_ scannedMRZ: String) -> Bool {
        guard scannedMRZ.count == mrz.count else { return false }
        return field(scannedMRZ, documentNumberRange) == field(mrz, documentNumberRange)
            && field(scannedMRZ, dateOfBirthRange) == field(mrz, dateOfBirthRange)
            && field(scannedMRZ, expiryDateRange) == field(mrz, expiryDateRange)
    }

    private static func field(_ s: String, _ range: Range<Int>) -> Substring {
        let start = s.index(s.startIndex, offsetBy: range.lowerBound)
        let end = s.index(s.startIndex, offsetBy: range.upperBound)
        return s[start..<end]
    }
}
