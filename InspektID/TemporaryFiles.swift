//
//  TemporaryFiles.swift
//  InspektID
//

import Foundation

/// Temporary copies of document data that the app writes for sharing, or that iOS makes
/// when a file is imported. They hold the same data as a scan (face image, MRZ, raw chip
/// files), so they're written with complete file protection and removed as soon as
/// they're no longer needed, and on Reset All History.
enum TemporaryFiles {

    private static var exportsDirectory: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("Exports", isDirectory: true)
    }

    /// Writes `data` to a new file named `filename` for the share sheet. Remove it with
    /// `removeExport(_:)` when sharing finishes.
    static func writeExport(_ data: Data, filename: String) throws -> URL {
        let dir = exportsDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(
            at: dir, withIntermediateDirectories: true,
            attributes: [.protectionKey: FileProtectionType.complete]
        )
        let url = dir.appendingPathComponent(filename)
        try data.write(to: url, options: [.atomic, .completeFileProtection])
        return url
    }

    /// Removes a file written by `writeExport(_:filename:)`, with its directory.
    static func removeExport(_ url: URL) {
        try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
    }

    /// Removes an imported file if it's a copy iOS made inside the app's sandbox (the
    /// document picker's copy in tmp/, or an "Open In" copy in Documents/Inbox).
    /// Files opened in place from elsewhere (e.g. iCloud Drive) are never touched.
    static func removeImportedCopy(_ url: URL) {
        let path = url.standardizedFileURL.resolvingSymlinksInPath().path
        let isAppOwned = appOwnedImportDirectories.contains { dir in
            path.hasPrefix(dir.standardizedFileURL.resolvingSymlinksInPath().path + "/")
        }
        guard isAppOwned else { return }
        try? FileManager.default.removeItem(at: url)
    }

    /// Removes every export and imported copy. Called by Reset All History.
    static func removeAll() {
        let fm = FileManager.default
        try? fm.removeItem(at: exportsDirectory)
        removeLegacyExports()
        for dir in appOwnedImportDirectories {
            guard let contents = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else { continue }
            for item in contents where item.pathExtension.lowercased() == "gmrtd" || dir != fm.temporaryDirectory {
                try? fm.removeItem(at: item)
            }
        }
    }

    /// Removes the share-sheet copies that version 1.3.1 and earlier left behind: they wrote
    /// each one to its own tmp/<UUID>/ folder and never deleted it. Called at launch, so
    /// updating is enough, and by Reset All History. A folder holding any other kind of
    /// file isn't one of these, so it's left alone.
    static func removeLegacyExports(in directory: URL = FileManager.default.temporaryDirectory) {
        let fm = FileManager.default
        guard let contents = try? fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) else { return }
        for folder in contents where UUID(uuidString: folder.lastPathComponent) != nil {
            guard let files = try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil),
                  !files.isEmpty,
                  files.allSatisfy({ legacyExportExtensions.contains($0.pathExtension) }) else { continue }
            try? fm.removeItem(at: folder)
        }
    }

    private static let legacyExportExtensions: Set<String> = ["gmrtd", "bin", "cbor"]

    private static var appOwnedImportDirectories: [URL] {
        let fm = FileManager.default
        var dirs = [fm.temporaryDirectory]
        if let documents = fm.urls(for: .documentDirectory, in: .userDomainMask).first {
            dirs.append(documents.appendingPathComponent("Inbox", isDirectory: true))
        }
        if let bundleID = Bundle.main.bundleIdentifier {
            dirs.append(fm.temporaryDirectory.appendingPathComponent("\(bundleID)-Inbox", isDirectory: true))
        }
        return dirs
    }
}
