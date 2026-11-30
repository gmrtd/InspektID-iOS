//
//  AboutViewController.swift
//  InspektID
//

import UIKit
import GmrtdKit

// MARK: - Text cell

private final class AboutTextCell: UITableViewCell {
    private let bodyLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none

        bodyLabel.font = .preferredFont(forTextStyle: .body)
        bodyLabel.textColor = .label
        bodyLabel.numberOfLines = 0
        bodyLabel.adjustsFontForContentSizeCategory = true
        bodyLabel.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(bodyLabel)
        NSLayoutConstraint.activate([
            bodyLabel.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 12),
            bodyLabel.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -12),
            bodyLabel.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            bodyLabel.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(text: String) { bodyLabel.text = text }
}

// MARK: - View controller

final class AboutViewController: UITableViewController {

    // MARK: - Model

    private enum Row {
        case text(String)
        case keyValue(String, String)
        case link(String, URL)
    }

    private struct AboutSection {
        let title: String
        let rows: [Row]
    }

    private enum Reuse {
        static let text     = "AboutTextCell"
        static let keyValue = "KeyValueCell"
        static let link     = "LinkCell"
    }

    // Sections are static content; versions resolved once at creation time.
    private let sections: [AboutSection] = {
        let appVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"

        return [
            AboutSection(title: "Version", rows: [
                .keyValue("App Version",       appVersion),
                .keyValue("GmrtdKit Version",  GmrtdKitVersionInfo.kit),
                .keyValue("GmrtdCore Version", GmrtdKitVersionInfo.core)
            ]),
            AboutSection(title: "About This App", rows: [
                .text(
                    "Inspekt.ID reads, verifies, and displays the information stored in a biometric " +
                    "passport or identity card — your own, or one you're inspecting on someone else's " +
                    "behalf. It checks that the chip data has not been altered since the document was " +
                    "issued, and where supported, confirms that the chip itself is genuine and not a " +
                    "clone. " +
                    "All document reading, verification, and chip communication happens entirely on " +
                    "your device — the document's personal data and chip contents are never sent to any " +
                    "server. See Privacy below " +
                    "for details on analytics and exporting scans."
                )
            ]),
            AboutSection(title: "How It Works", rows: [
                .text(
                    "To unlock the chip, the app needs a key derived from your document. " +
                    "There are two ways to provide this:\n\n" +
                    "Scan the MRZ — use your camera to read the Machine Readable Zone, the two or " +
                    "three lines of text printed at the bottom of your document's data page.\n\n" +
                    "Enter a CAN — some identity cards display a Card Access Number (CAN) on the front. " +
                    "You can type this in directly instead of scanning.\n\n" +
                    "Once the key is derived, the app uses your phone's NFC reader to communicate " +
                    "with the chip embedded in the document."
                )
            ]),
            AboutSection(title: "Technology", rows: [
                .text(
                    "Chip reading is powered by two open-source GMRTD libraries. GmrtdCore is an " +
                    "open standard implementation of ICAO 9303 — the international specification for " +
                    "biometric travel documents, including electronic passports and identity cards — " +
                    "written in Go. GmrtdKit is the Swift package that wraps GmrtdCore for iOS, driving " +
                    "the NFC session and exposing its results as native Swift types.\n\n" +
                    "Together they perform Passive Authentication — verifying the document's digital " +
                    "signature to confirm the chip data is genuine and unaltered. Where the document " +
                    "supports it, they also perform Chip Authentication or Active Authentication to " +
                    "confirm the chip is the original and has not been cloned."
                ),
                .link("GmrtdCore (gmrtd) on GitHub", URL(string: "https://github.com/gmrtd/gmrtd")!),
                .link("GmrtdKit (gmrtd-ios) on GitHub", URL(string: "https://github.com/gmrtd/gmrtd-ios")!)
            ]),
            AboutSection(title: "Privacy", rows: [
                .text(
                    "At the start of each scan, choose Scan and Save to History or Scan Without Saving. " +
                    "With Scan Without Saving, you can view the result once and export it if you choose.\n\n" +
                    "The camera frames, the MRZ read by the camera, and any CAN you enter are used in memory. " +
                    "The chip contains its own copy of the MRZ in Data Group 1 (DG1). Saved scans and exports include that copy. " +
                    "iOS protects saved scans with file encryption. Your iCloud or computer backups can include them.\n\n" +
                    "You can delete individual scans from the Scan History screen, or clear all history from Settings.\n\n" +
                    "From a scan result, you can export the scanned document's data using the share " +
                    "button to save or send it elsewhere — for example to Files, Mail, or another app. " +
                    "Exported files are not encrypted by Inspekt.ID, so handle them as you would the " +
                    "original document.\n\n" +
                    "You can import an exported file back into Inspekt.ID later, or on another device — " +
                    "open it from Files, AirDrop, or the share sheet, or use the import button on the " +
                    "Scan History screen. Imported documents are added to your history alongside live " +
                    "scans.\n\n" +
                    (AppAnalytics.isAvailable
                     ? "Unless you turn off Share Usage Data in Settings, Inspekt.ID sends usage analytics " +
                       "and crash reports — such as document type, issuing country, scan duration, and " +
                       "error codes — to help us improve reliability. They never include your name, date " +
                       "of birth, document number, photo, or any data read from the chip."
                     : "This build of the app doesn't include analytics or crash reporting.")
                ),
                .link("Privacy Policy", URL(string: "https://inspekt.id/privacy")!)
            ])
        ]
    }()

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "About"
        tableView.register(AboutTextCell.self, forCellReuseIdentifier: Reuse.text)
        tableView.register(KeyValueCell.self,  forCellReuseIdentifier: Reuse.keyValue)
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: Reuse.link)
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 60
    }

    // MARK: - Data source

    override func numberOfSections(in tableView: UITableView) -> Int {
        sections.count
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        sections[section].title
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        sections[section].rows.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        switch sections[indexPath.section].rows[indexPath.row] {
        case .text(let body):
            let cell = tableView.dequeueReusableCell(withIdentifier: Reuse.text, for: indexPath) as! AboutTextCell
            cell.configure(text: body)
            return cell
        case .keyValue(let key, let value):
            let cell = tableView.dequeueReusableCell(withIdentifier: Reuse.keyValue, for: indexPath) as! KeyValueCell
            cell.configure(key: key, value: value)
            return cell
        case .link(let label, _):
            let cell = tableView.dequeueReusableCell(withIdentifier: Reuse.link, for: indexPath)
            var config = cell.defaultContentConfiguration()
            config.text = label
            config.textProperties.color = .tintColor
            cell.contentConfiguration = config
            cell.accessoryType = .disclosureIndicator
            return cell
        }
    }

    // MARK: - Selection

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard case .link(_, let url) = sections[indexPath.section].rows[indexPath.row] else { return }
        UIApplication.shared.open(url)
    }
}
