//
//  DG14Sections.swift
//  InspektID
//

import GmrtdKit
import UIKit

// MARK: - DG14 detail section generators

func dg14PaceInfoSections(_ items: [JSON]) -> [PassportSection] {
    items.enumerated().map { (i, item) in
        var rows: [PassportRow] = []
        if let v = item["protocol"].string { rows.append(.init(kind: .keyValue(key: "Protocol",     value: formatOid(v)))) }
        if let v = item["version"].int     { rows.append(.init(kind: .keyValue(key: "Version",      value: "\(v)"))) }
        if let v = item["parameterId"].int { rows.append(.init(kind: .keyValue(key: "Parameter ID", value: "\(v)"))) }
        return PassportSection(title: nil, footer: nil, rows: rows)
    }
}

func dg14ChipAuthInfoSections(_ items: [JSON]) -> [PassportSection] {
    items.enumerated().map { (i, item) in
        var rows: [PassportRow] = []
        if let v = item["protocol"].string { rows.append(.init(kind: .keyValue(key: "Protocol", value: formatOid(v)))) }
        if let v = item["version"].int     { rows.append(.init(kind: .keyValue(key: "Version",  value: "\(v)"))) }
        if let v = item["keyId"].int       { rows.append(.init(kind: .keyValue(key: "Key ID",   value: "\(v)"))) }
        return PassportSection(title: nil, footer: nil, rows: rows)
    }
}

func dg14TermAuthInfoSections(_ items: [JSON]) -> [PassportSection] {
    items.enumerated().map { (i, item) in
        var rows: [PassportRow] = []
        if let v = item["protocol"].string { rows.append(.init(kind: .keyValue(key: "Protocol", value: formatOid(v)))) }
        if let v = item["version"].int     { rows.append(.init(kind: .keyValue(key: "Version",  value: "\(v)"))) }
        return PassportSection(title: nil, footer: nil, rows: rows)
    }
}

func dg14ChipAuthPubKeyInfoSections(_ items: [JSON]) -> [PassportSection] {
    items.enumerated().map { (i, item) in
        var rows: [PassportRow] = []
        if let v = item["protocol"].string { rows.append(.init(kind: .keyValue(key: "Protocol", value: formatOid(v)))) }
        if let v = item["keyId"].int       { rows.append(.init(kind: .keyValue(key: "Key ID",   value: "\(v)"))) }
        if !item["chipAuthenticationPublicKey"].isNull {
            rows.append(.init(kind: .link(
                title: "Public Key",
                subtitle: "View details",
                detail: .sections(
                    title: "Chip Auth Public Key",
                    sections: chipAuthPublicKeySections(item["chipAuthenticationPublicKey"])
                )
            )))
        }
        return PassportSection(title: items.count > 1 ? "Item \(i + 1)" : nil, footer: nil, rows: rows)
    }
}

func dg14UnhandledInfoSections(_ items: [JSON]) -> [PassportSection] {
    items.enumerated().map { (i, item) in
        var rows: [PassportRow] = []
        if let v = item["protocol"].string { rows.append(.init(kind: .keyValue(key: "Protocol", value: formatOid(v)))) }
        if let rawBytes = item["raw"].data {
            rows.append(.init(kind: .link(
                title: "Raw",
                subtitle: "\(rawBytes.count) bytes",
                detail: .hexDump(title: "Raw", data: rawBytes)
            )))
        }
        return PassportSection(title: items.count > 1 ? "Item \(i + 1)" : nil, footer: nil, rows: rows)
    }
}

func chipAuthPublicKeySections(_ key: JSON) -> [PassportSection] {
    var rows: [PassportRow] = []
    if let algo = key["algorithm"]["algorithm"].string {
        rows.append(.init(kind: .keyValue(key: "Algorithm", value: formatOid(algo))))
    }
    if let paramBytes = key["algorithm"]["parameters"].data {
        rows.append(.init(kind: .link(
            title: "Parameters",
            subtitle: "\(paramBytes.count) bytes",
            detail: .hexDump(title: "Parameters", data: paramBytes)
        )))
    }
    if let keyBytes = key["subjectPublicKey"].data {
        rows.append(.init(kind: .link(
            title: "Public Key",
            subtitle: "\(keyBytes.count) bytes",
            detail: .hexDump(title: "Public Key", data: keyBytes)
        )))
    }
    return [PassportSection(title: nil, footer: nil, rows: rows)]
}
