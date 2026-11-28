//
//  HistoryGrouping.swift
//  InspektID
//

import Foundation

struct HistorySection {
    let title: String
    var items: [ScanHistoryItem]
}

/// How the History screen groups and searches saved scans.
enum HistoryGrouping {

    /// Date sections, newest first, leaving out empty ones. "This Week" is the 7 days
    /// before yesterday. Items keep their order, which `ScanHistoryStore` makes newest-first.
    static func group(_ items: [ScanHistoryItem],
                      now: Date = Date(),
                      calendar: Calendar = .current) -> [HistorySection] {
        let startOfToday     = calendar.startOfDay(for: now)
        let startOfYesterday = calendar.date(byAdding: .day, value: -1, to: startOfToday)!
        let startOfThisWeek  = calendar.date(byAdding: .day, value: -7, to: startOfToday)!

        var buckets: [(title: String, items: [ScanHistoryItem])] = [
            ("Today",     []),
            ("Yesterday", []),
            ("This Week", []),
            ("Older",     [])
        ]

        for item in items {
            if item.scannedAt >= startOfToday {
                buckets[0].items.append(item)
            } else if item.scannedAt >= startOfYesterday {
                buckets[1].items.append(item)
            } else if item.scannedAt >= startOfThisWeek {
                buckets[2].items.append(item)
            } else {
                buckets[3].items.append(item)
            }
        }

        return buckets
            .filter { !$0.items.isEmpty }
            .map    { HistorySection(title: $0.title, items: $0.items) }
    }

    /// One "Results" section with the items whose name or document number contains the
    /// query (case-insensitive), or no sections when nothing matches.
    static func searchResults(_ items: [ScanHistoryItem], query: String) -> [HistorySection] {
        let lower = query.lowercased()
        let filtered = items.filter {
            $0.displayName.lowercased().contains(lower) ||
            $0.documentNumber.lowercased().contains(lower)
        }
        return filtered.isEmpty ? [] : [HistorySection(title: "Results", items: filtered)]
    }
}
