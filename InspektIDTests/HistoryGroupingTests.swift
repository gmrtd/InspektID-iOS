//
//  HistoryGroupingTests.swift
//  InspektIDTests
//

import Foundation
import Testing
@testable import InspektID

struct HistoryGroupingTests {

    private let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Paris")!
        return c
    }()

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12, _ min: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    private func item(_ name: String, _ scannedAt: Date, number: String = "X") -> ScanHistoryItem {
        ScanHistoryItem(id: UUID(), scannedAt: scannedAt, cborData: nil,
                        displayName: name, documentNumber: number, issuingState: "FRA")
    }

    private func titlesAndNames(_ sections: [HistorySection]) -> [String: [String]] {
        Dictionary(uniqueKeysWithValues: sections.map { ($0.title, $0.items.map(\.displayName)) })
    }

    @Test func groupsByDayBoundaries() {
        let now = date(2026, 11, 28, 9)
        let items = [
            item("today-midnight", date(2026, 11, 28, 0, 0)),
            item("yesterday-late", date(2026, 11, 27, 23, 59)),
            item("yesterday-midnight", date(2026, 11, 27, 0, 0)),
            item("week-start", date(2026, 11, 21, 0, 0)),
            item("just-older", date(2026, 11, 20, 23, 59)),
        ]
        let sections = HistoryGrouping.group(items, now: now, calendar: calendar)
        #expect(sections.map(\.title) == ["Today", "Yesterday", "This Week", "Older"])
        #expect(titlesAndNames(sections) == [
            "Today": ["today-midnight"],
            "Yesterday": ["yesterday-late", "yesterday-midnight"],
            "This Week": ["week-start"],
            "Older": ["just-older"],
        ])
    }

    @Test func leavesOutEmptySections() {
        let now = date(2026, 11, 28)
        let sections = HistoryGrouping.group([item("old", date(2025, 1, 1))], now: now, calendar: calendar)
        #expect(sections.map(\.title) == ["Older"])
        #expect(HistoryGrouping.group([], now: now, calendar: calendar).isEmpty)
    }

    @Test func handlesADaylightSavingChange() {
        // Clocks went back in Paris on 2026-10-25, so that day had 25 hours.
        let now = date(2026, 10, 26, 0, 30)
        let items = [
            item("yesterday-early", date(2026, 10, 25, 0, 30)),
            item("two-days-ago", date(2026, 10, 24, 23, 30)),
        ]
        let sections = HistoryGrouping.group(items, now: now, calendar: calendar)
        #expect(titlesAndNames(sections) == [
            "Yesterday": ["yesterday-early"],
            "This Week": ["two-days-ago"],
        ])
    }

    @Test func searchMatchesNameOrDocumentNumberIgnoringCase() {
        let items = [
            item("Jane Doe", date(2026, 1, 1), number: "AB123"),
            item("John Smith", date(2026, 1, 2), number: "CD456"),
        ]
        #expect(titlesAndNames(HistoryGrouping.searchResults(items, query: "jane")) == ["Results": ["Jane Doe"]])
        #expect(titlesAndNames(HistoryGrouping.searchResults(items, query: "cd4")) == ["Results": ["John Smith"]])
        #expect(titlesAndNames(HistoryGrouping.searchResults(items, query: "o")) == ["Results": ["Jane Doe", "John Smith"]])
        #expect(HistoryGrouping.searchResults(items, query: "zzz").isEmpty)
    }
}
