//
//  JsonParser.swift
//  InspektID
//
//  Created by Oscar Sanderson on 15/9/25.
//

import Foundation

struct JSON {
    private let value: Any
    init(_ value: Any) { self.value = value }

    // MARK: - Typed accessors
    var string: String? { value as? String }
    var int: Int? { value as? Int }
    var double: Double? { value as? Double }
    var bool: Bool? { value as? Bool }

    var array: [JSON]? { (value as? [Any])?.map { JSON($0) } }
    var dictionary: [String: JSON]? { (value as? [String: Any])?.mapValues { JSON($0) } }

    // MARK: - Subscripts
    subscript(key: String) -> JSON {
        if let dict = value as? [String: Any], let v = dict[key] { return JSON(v) }
        return JSON(NSNull())
    }
    subscript(index: Int) -> JSON {
        if let arr = value as? [Any], arr.indices.contains(index) { return JSON(arr[index]) }
        return JSON(NSNull())
    }

    var isNull: Bool { value is NSNull }
}

// MARK: - Entry point
extension JSON {
    static func parse(_ data: Data) throws -> JSON {
        let obj = try JSONSerialization.jsonObject(with: data, options: [])
        return JSON(obj)
    }
}

// MARK: - Byte / Data helpers
extension JSON {
    // Returns Data if this JSON value looks like bytes:
    // - [UInt8] or [Int 0...255]
    // - Base64 string (optionally "data:*;base64,..." prefixed)
    // - Hex string like "FFA0..." (even length)
    var data: Data? {
        // 1) Already Data
        if let d = value as? Data { return d }

        // 2) [UInt8]
        if let arr = value as? [UInt8] { return Data(arr) }

        // 3) [Int] where all 0...255
        if let ints = value as? [Int], ints.allSatisfy({ 0...255 ~= $0 }) {
            return Data(ints.map { UInt8($0) })
        }

        // 4) String: Base64 (with optional data-URI prefix) or Hex
        if var s = value as? String {
            s = s.trimmingCharacters(in: .whitespacesAndNewlines)

            // data:...;base64, prefix
            if let comma = s.firstIndex(of: ","), s.contains(";base64") && s.lowercased().hasPrefix("data:") {
                s = String(s[s.index(after: comma)...])
            }

            // Try Base64 first
            if let d = Data(base64Encoded: s, options: [.ignoreUnknownCharacters]) {
                return d
            }

            // Try hex (even length, 0-9a-fA-F)
            if let d = Data(hexString: s) {
                return d
            }
        }

        return nil
    }

    // Convenience: returns `[UInt8]` if `data` could be formed.
    var bytes: [UInt8]? { data.map { Array($0) } }
}

// MARK: - Small Data utilities
private extension Data {
    init?(hexString: String) {
        let trimmed = hexString.replacingOccurrences(of: " ", with: "")
                               .replacingOccurrences(of: "_", with: "")
                               .replacingOccurrences(of: "0x", with: "")
                               .replacingOccurrences(of: "0X", with: "")
        guard trimmed.count % 2 == 0 else { return nil }
        var out = [UInt8]()
        out.reserveCapacity(trimmed.count / 2)

        var idx = trimmed.startIndex
        while idx < trimmed.endIndex {
            let next = trimmed.index(idx, offsetBy: 2)
            let byteStr = trimmed[idx..<next]
            guard let b = UInt8(byteStr, radix: 16) else { return nil }
            out.append(b)
            idx = next
        }
        self = Data(out)
    }
}
