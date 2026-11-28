//
//  CANInput.swift
//  InspektID
//

import Foundation

/// Input rules for the six-digit Card Access Number (CAN) printed on the document.
enum CANInput {
    static let length = 6

    /// Only ASCII 0–9. Unicode has many other digits (for example "٣" or "３"), and
    /// `Character.isNumber` also accepts "½" or "Ⅷ", but the chip's PACE key is derived
    /// from the ASCII digits, so anything else would make access control fail.
    static func isDigit(_ character: Character) -> Bool {
        character.isASCII && character.isNumber
    }

    /// The text reduced to at most `length` ASCII digits.
    static func sanitized(_ text: String) -> String {
        String(text.filter(isDigit).prefix(length))
    }

    /// Whether replacing `range` of `current` with `replacement` (typing, deleting or
    /// pasting) is allowed: digits only, and no more than `length` of them.
    static func allowsEdit(current: String, range: NSRange, replacement: String) -> Bool {
        guard replacement.allSatisfy(isDigit) else { return false }
        let projected = (current as NSString).replacingCharacters(in: range, with: replacement)
        return projected.count <= length
    }
}
