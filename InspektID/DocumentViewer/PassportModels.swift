//
//  PassportModels.swift
//  InspektID
//

import Foundation
import UIKit

// MARK: - Models

struct PassportSection: Hashable {
    var id = UUID()
    var title: String?
    var footer: String?
    var rows: [PassportRow]

    // Hashable via id only to avoid hashing nested content like images
    static func == (lhs: PassportSection, rhs: PassportSection) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

// Visual severity for at-a-glance security/verification indicators.
enum SecurityTone {
    case success, warning, failure, unknown

    var color: UIColor {
        switch self {
        case .success: return .systemGreen
        case .warning: return .systemOrange
        case .failure: return .systemRed
        case .unknown: return .secondaryLabel
        }
    }

    var symbolName: String {
        switch self {
        case .success: return "checkmark.shield.fill"
        case .warning: return "exclamationmark.triangle.fill"
        case .failure: return "xmark.shield.fill"
        case .unknown: return "questionmark.circle.fill"
        }
    }

    // Higher = worse; used to pick an overall verdict from several individual checks.
    var severityRank: Int {
        switch self {
        case .success: return 0
        case .warning: return 1
        case .unknown: return 2
        case .failure: return 3
        }
    }
}

struct PassportRow: Hashable {
    enum Kind {
        case keyValue(key: String, value: String)
        case monoKeyValue(key: String, value: String)
        case shortText(title: String, text: String)
        case longText(title: String, text: String)
        case image(title: String?, image: UIImage)
        case link(title: String, subtitle: String?, detail: DetailContent)
        // A compact icon+title status indicator (e.g. verification results). `detail` is
        // pushed on tap when present; a nil detail renders a non-interactive summary row.
        case status(title: String, tone: SecurityTone, emphasized: Bool, detail: DetailContent?)
    }

    enum DetailContent {
        case text(title: String, body: String)
        case image(title: String, image: UIImage)
        case keyValues(title: String, items: [(String, String)])
        case sections(title: String, sections: [PassportSection])
        case hexDump(title: String, data: Data)
    }

    var id = UUID()
    var kind: Kind

    // Hashable via id only (UIImage isn’t Hashable)
    static func == (lhs: PassportRow, rhs: PassportRow) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
