//
//  Formatting.swift
//  InspektID
//

import Foundation
import GmrtdKit

func formatDocumentType(_ code: String) -> String {
    switch code.uppercased().first {
    case "P": return "Passport"
    case "I": return "Identity Card"
    default:  return "Unknown"
    }
}

func formatOid(_ oid: String) -> String {
    let desc = oidDescription(oid)
    return desc.isEmpty ? oid : "\(desc) (\(oid))"
}

func formatSex(_ raw: String) -> String {
    switch raw.uppercased() {
    case "M": return "Male"
    case "F": return "Female"
    case "X": return "Unspecified"
    default:  return raw
    }
}

func formatYYMMDD(from input: String) -> String {
    guard input.count == 6, input.allSatisfy(\.isNumber) else { return input }
    let yy = Int(input.prefix(2)) ?? 0
    let mm = Int(input.dropFirst(2).prefix(2)) ?? 0
    let dd = Int(input.suffix(2)) ?? 0
    guard (1...12).contains(mm), (1...31).contains(dd) else { return input }
    var components = DateComponents()
    components.year = 2000 + yy  // arbitrary century — only needed to satisfy DateFormatter
    components.month = mm
    components.day = dd
    guard let date = Calendar.current.date(from: components) else { return input }
    let df = DateFormatter()
    df.setLocalizedDateFormatFromTemplate("ddMMMyy")
    return df.string(from: date)
}

func formatYYYYMMDD(from input: String) -> String {
    guard input.count == 8, input.allSatisfy(\.isNumber) else { return input }
    let parser = DateFormatter()
    parser.locale = Locale(identifier: "en_US_POSIX")
    parser.dateFormat = "yyyyMMdd"
    guard let date = parser.date(from: input) else { return input }
    return DateFormatter.localizedString(from: date, dateStyle: .medium, timeStyle: .none)
}

// Date fields vary in width depending on source: DG11/DG12 use explicit-century
// YYYYMMDD, raw DG1 MRZ uses century-less YYMMDD. Dispatch on length rather than
// assume a fixed width per field — a wrong assumption here previously left the
// summary view's Expiry row unformatted.
func formatDate(_ input: String) -> String {
    switch input.count {
    case 8: return formatYYYYMMDD(from: input)
    case 6: return formatYYMMDD(from: input)
    default: return input
    }
}

extension Data {
    /// Upper-case hex bytes separated by spaces, e.g. "0A 1B FF".
    var spacedHex: String {
        map { String(format: "%02X", $0) }.joined(separator: " ")
    }
}
