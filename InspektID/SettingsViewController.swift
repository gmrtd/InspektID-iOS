//
//  SettingsViewController.swift
//  InspektID
//

import UIKit

final class SettingsViewController: UITableViewController {

    // MARK: - Model

    private enum Item: Equatable {
        case resetHistory
        case resetSettings
        case toggle(String)
        case about
        case privacyPolicy
    }

    private static let privacyPolicyURL = URL(string: "https://inspekt.id/privacy")!

    private struct Section {
        let title: String?
        let footer: String?
        let items: [Item]
    }

    private let sections: [Section] = [
        Section(
            title: "About",
            footer: nil,
            items: [.about, .privacyPolicy]
        ),
    ] + (AppAnalytics.isAvailable ? [
        Section(
            title: "Usage Data",
            footer: "Sends usage analytics and crash reports to help improve chip reading. They never include your name, date of birth, document number, photo or any data read from the chip. They do include the document type and issuing country, linked to a random identifier for this installation.",
            items: [.toggle("Share Usage Data")]
        ),
    ] : []) + [
        Section(
            title: "Require Authentic Document",
            footer: "Fails the scan unless the document is verifiably authentic: its data must pass Passive Authentication, and if the chip offers Active Authentication, Chip Authentication or PACE-CAM, at least one must succeed. When off, every readable document is shown, with its verification result displayed in the details.",
            items: [.toggle("Require Authentic Document")]
        ),
        Section(
            title: "Extended Length",
            footer: "Allows larger data blocks to be read in a single command, speeding up chip reads. If a document doesn't support this, the app automatically falls back to smaller blocks. Disable this only if chip reading still fails repeatedly with a specific document.",
            items: [.toggle("Extended Length")]
        ),
        Section(
            title: "Skip PACE",
            footer: "Forces the use of Basic Access Control (BAC), bypassing PACE even when it is supported by the document. This option is intended for development and testing and should not normally be enabled.",
            items: [.toggle("Skip PACE")]
        ),
        Section(
            title: "Allow BAC Fallback On PACE Error",
            footer: "If PACE is attempted and fails, falls back to Basic Access Control (BAC) instead of failing the read. Has no effect if Skip PACE is enabled, since PACE is never attempted in that case.",
            items: [.toggle("Allow BAC Fallback On PACE Error")]
        ),
        Section(
            title: "Disable PACE Polling",
            footer: "Prevents .pace from being included when polling for the NFC chip, so only .iso14443 is used during discovery. This is a developer setting for testing connectivity if problems are observed polling for the chip, and should not normally be enabled.",
            items: [.toggle("Disable PACE Polling")]
        ),
        Section(
            title: "Skip Images",
            footer: "Skips image data groups (DG2, DG7). Enable this to speed up reading when images are not required.",
            items: [.toggle("Skip Images")]
        ),
        Section(
            title: "Reset",
            footer: nil,
            items: [.resetHistory, .resetSettings]
        ),
    ]

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Settings"
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "Basic")
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 44
        tableView.sectionFooterHeight = UITableView.automaticDimension
        tableView.estimatedSectionFooterHeight = 44
    }

    // MARK: - Data source

    override func numberOfSections(in tableView: UITableView) -> Int { sections.count }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        sections[section].title
    }

    override func tableView(_ tableView: UITableView, viewForFooterInSection section: Int) -> UIView? {
        guard let text = sections[section].footer else { return nil }
        let label = UILabel()
        label.text = text
        label.font = .preferredFont(forTextStyle: .footnote)
        label.textColor = .secondaryLabel
        label.numberOfLines = 0
        label.translatesAutoresizingMaskIntoConstraints = false
        let container = UIView()
        container.addSubview(label)
        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: container.topAnchor, constant: 8),
            label.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -8),
            label.leadingAnchor.constraint(equalTo: container.layoutMarginsGuide.leadingAnchor),
            label.trailingAnchor.constraint(equalTo: container.layoutMarginsGuide.trailingAnchor)
        ])
        return container
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        sections[section].items.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        switch sections[indexPath.section].items[indexPath.row] {

        case .resetHistory:
            let cell = tableView.dequeueReusableCell(withIdentifier: "Basic", for: indexPath)
            var config = cell.defaultContentConfiguration()
            config.text = "Reset All History"
            config.textProperties.color = .systemRed
            cell.contentConfiguration = config
            cell.accessoryType = .none
            cell.accessoryView = nil
            return cell

        case .resetSettings:
            let cell = tableView.dequeueReusableCell(withIdentifier: "Basic", for: indexPath)
            var config = cell.defaultContentConfiguration()
            config.text = "Reset Settings to Defaults"
            config.textProperties.color = .systemRed
            cell.contentConfiguration = config
            cell.accessoryType = .none
            cell.accessoryView = nil
            return cell

        case .toggle(let label):
            let cell = tableView.dequeueReusableCell(withIdentifier: "Basic", for: indexPath)
            var config = cell.defaultContentConfiguration()
            config.text = "Enabled"
            cell.contentConfiguration = config
            cell.selectionStyle = .none
            let sw = UISwitch()
            switch label {
            case "Skip PACE":
                sw.isOn = UserDefaults.skipPaceEnabled
                sw.addTarget(self, action: #selector(skipPaceToggled(_:)), for: .valueChanged)
            case "Allow BAC Fallback On PACE Error":
                sw.isOn = UserDefaults.allowBacFallbackOnPaceErrorEnabled
                sw.addTarget(self, action: #selector(allowBacFallbackOnPaceErrorToggled(_:)), for: .valueChanged)
            case "Disable PACE Polling":
                sw.isOn = UserDefaults.disablePacePollingEnabled
                sw.addTarget(self, action: #selector(disablePacePollingToggled(_:)), for: .valueChanged)
            case "Require Authentic Document":
                sw.isOn = UserDefaults.requireAuthenticDocumentEnabled
                sw.addTarget(self, action: #selector(requireAuthenticDocumentToggled(_:)), for: .valueChanged)
            case "Share Usage Data":
                sw.isOn = AppAnalytics.isCollectionEnabled
                sw.addTarget(self, action: #selector(shareUsageDataToggled(_:)), for: .valueChanged)
            case "Skip Images":
                sw.isOn = UserDefaults.skipImagesEnabled
                sw.addTarget(self, action: #selector(skipImagesToggled(_:)), for: .valueChanged)
            default:
                sw.isOn = UserDefaults.extendedLengthEnabled
                sw.addTarget(self, action: #selector(extendedLengthToggled(_:)), for: .valueChanged)
            }
            cell.accessoryView = sw
            return cell

        case .about:
            let cell = tableView.dequeueReusableCell(withIdentifier: "Basic", for: indexPath)
            var config = cell.defaultContentConfiguration()
            config.text = "About Inspekt.ID"
            cell.contentConfiguration = config
            cell.accessoryType = .disclosureIndicator
            cell.accessoryView = nil
            return cell

        case .privacyPolicy:
            let cell = tableView.dequeueReusableCell(withIdentifier: "Basic", for: indexPath)
            var config = cell.defaultContentConfiguration()
            config.text = "Privacy Policy"
            cell.contentConfiguration = config
            cell.accessoryType = .disclosureIndicator
            cell.accessoryView = nil
            return cell
        }
    }

    // MARK: - Selection

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)

        switch sections[indexPath.section].items[indexPath.row] {

        case .resetHistory:
            confirmResetHistory()

        case .resetSettings:
            confirmResetSettings()

        case .toggle:
            break

        case .about:
            navigationController?.pushViewController(AboutViewController(), animated: true)

        case .privacyPolicy:
            UIApplication.shared.open(Self.privacyPolicyURL)
        }
    }

    // MARK: - Toggle actions

    @objc private func extendedLengthToggled(_ sender: UISwitch) {
        UserDefaults.extendedLengthEnabled = sender.isOn
    }

    @objc private func skipPaceToggled(_ sender: UISwitch) {
        UserDefaults.skipPaceEnabled = sender.isOn
    }

    @objc private func allowBacFallbackOnPaceErrorToggled(_ sender: UISwitch) {
        UserDefaults.allowBacFallbackOnPaceErrorEnabled = sender.isOn
    }

    @objc private func disablePacePollingToggled(_ sender: UISwitch) {
        UserDefaults.disablePacePollingEnabled = sender.isOn
    }

    @objc private func skipImagesToggled(_ sender: UISwitch) {
        UserDefaults.skipImagesEnabled = sender.isOn
    }

    @objc private func shareUsageDataToggled(_ sender: UISwitch) {
        AppAnalytics.isCollectionEnabled = sender.isOn
    }

    @objc private func requireAuthenticDocumentToggled(_ sender: UISwitch) {
        UserDefaults.requireAuthenticDocumentEnabled = sender.isOn
    }

    // MARK: - Reset

    /// The row's index path, for anchoring the iPad action-sheet popover; looked up rather
    /// than hard-coded so it stays right when sections are added or reordered.
    private func resetRowIndexPath(_ item: Item) -> IndexPath? {
        for (section, s) in sections.enumerated() {
            if let row = s.items.firstIndex(of: item) { return IndexPath(row: row, section: section) }
        }
        return nil
    }

    private func confirmResetSettings() {
        let ac = UIAlertController(
            title: "Reset Settings to Defaults?",
            message: "Extended Length will be enabled. Require Authentic Document, Skip PACE, Allow BAC Fallback On PACE Error, Disable PACE Polling, and Skip Images will be disabled.",
            preferredStyle: .actionSheet
        )
        ac.addAction(UIAlertAction(title: "Reset Settings", style: .destructive) { [weak self] _ in
            UserDefaults.extendedLengthEnabled             = true
            UserDefaults.skipPaceEnabled                   = false
            UserDefaults.allowBacFallbackOnPaceErrorEnabled = false
            UserDefaults.disablePacePollingEnabled         = false
            UserDefaults.skipImagesEnabled                 = false
            UserDefaults.requireAuthenticDocumentEnabled   = false
            self?.tableView.reloadData()
        })
        ac.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        ac.popoverPresentationController?.sourceView = resetRowIndexPath(.resetSettings).flatMap { tableView.cellForRow(at: $0) }
        present(ac, animated: true)
    }

    private func confirmResetHistory() {
        let ac = UIAlertController(
            title: "Reset All History?",
            message: "This will permanently delete all saved scans from this device. This cannot be undone.",
            preferredStyle: .actionSheet
        )
        ac.addAction(UIAlertAction(title: "Reset History", style: .destructive) { [weak self] _ in
            ScanHistoryStore.shared.deleteAll()
            TemporaryFiles.removeAll()
            self?.showResetConfirmation()
        })
        ac.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        // Required for iPad action sheets
        ac.popoverPresentationController?.sourceView = resetRowIndexPath(.resetHistory).flatMap { tableView.cellForRow(at: $0) }
        present(ac, animated: true)
    }

    private func showResetConfirmation() {
        let ac = UIAlertController(
            title: "History Cleared",
            message: "All saved scans have been deleted.",
            preferredStyle: .alert
        )
        ac.addAction(UIAlertAction(title: "OK", style: .default))
        present(ac, animated: true)
    }
}
