//
//  ScanHistoryStore.swift
//  InspektID
//

import Foundation

final class ScanHistoryStore {
    static let shared = ScanHistoryStore(fileURL: defaultFileURL)

    private var items: [ScanHistoryItem] = []

    private let fileURL: URL

    static let defaultFileURL: URL = {
        let dir = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        // Ensure the directory exists (it may not on first launch).
        // Protection applied here covers the dir itself; individual files carry their own class.
        try? FileManager.default.createDirectory(
            at: dir,
            withIntermediateDirectories: true,
            attributes: [.protectionKey: FileProtectionType.complete]
        )
        return dir.appendingPathComponent("scan_history.json")
    }()

    /// The app uses `shared`; tests pass a file in a temporary directory.
    init(fileURL: URL) {
        self.fileURL = fileURL
    }

    // MARK: - Public interface

    func load() {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return }
        migrateFileProtectionIfNeeded()
        do {
            let data = try Data(contentsOf: fileURL)
            items = try JSONDecoder().decode([ScanHistoryItem].self, from: data)
        } catch {
            // Corrupt or unreadable file — start with empty history rather than crashing
            items = []
        }
    }

    func all() -> [ScanHistoryItem] {
        items.sorted { $0.scannedAt > $1.scannedAt }
    }

    func append(_ item: ScanHistoryItem) {
        items.append(item)
        save()
    }

    func delete(id: UUID) {
        items.removeAll { $0.id == id }
        save()
    }

    func deleteAll() {
        items = []
        save()
    }

    // MARK: - Private

    private func save() {
        do {
            let data = try JSONEncoder().encode(items)
            try data.write(to: fileURL, options: [.atomic, .completeFileProtection])
        } catch {
            // Non-fatal: history simply won't persist for this session
            print("ScanHistoryStore: save failed —", error)
        }
    }

    // Retroactively applies NSFileProtectionComplete to files written before this
    // protection was enforced (e.g. after an app update). The next save() would also
    // achieve this via the .completeFileProtection write option, but an explicit
    // attribute set covers the window between install and first write.
    private func migrateFileProtectionIfNeeded() {
        let attrs = try? FileManager.default.attributesOfItem(atPath: fileURL.path)
        guard (attrs?[.protectionKey] as? FileProtectionType) != .complete else { return }
        try? FileManager.default.setAttributes(
            [.protectionKey: FileProtectionType.complete],
            ofItemAtPath: fileURL.path
        )
    }
}
