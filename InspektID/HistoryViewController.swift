//
//  HistoryViewController.swift
//  InspektID
//

import UIKit

// MARK: - Cell

final class HistoryCell: UITableViewCell {
    static let reuseID = "HistoryCell"

    private let nameLabel = UILabel()
    private let importedIcon = UIImageView(image: UIImage(systemName: "square.and.arrow.down"))
    private let docInfoLabel = UILabel()
    private let dateLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        accessoryType = .disclosureIndicator

        nameLabel.font = .preferredFont(forTextStyle: .body)
        nameLabel.adjustsFontForContentSizeCategory = true

        // Marks history entries brought in via file import rather than a live NFC read.
        importedIcon.tintColor = .secondaryLabel
        importedIcon.contentMode = .scaleAspectFit
        importedIcon.isHidden = true
        importedIcon.setContentHuggingPriority(.required, for: .horizontal)
        importedIcon.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            importedIcon.widthAnchor.constraint(equalToConstant: 14),
            importedIcon.heightAnchor.constraint(equalToConstant: 14)
        ])

        docInfoLabel.font = .preferredFont(forTextStyle: .subheadline)
        docInfoLabel.textColor = .secondaryLabel
        docInfoLabel.adjustsFontForContentSizeCategory = true

        dateLabel.font = .preferredFont(forTextStyle: .caption1)
        dateLabel.textColor = .tertiaryLabel
        dateLabel.textAlignment = .right
        dateLabel.setContentHuggingPriority(.required, for: .horizontal)
        dateLabel.setContentCompressionResistancePriority(.required, for: .horizontal)

        let nameRow = UIStackView(arrangedSubviews: [nameLabel, importedIcon])
        nameRow.axis = .horizontal
        nameRow.alignment = .center
        nameRow.spacing = 5

        let textStack = UIStackView(arrangedSubviews: [nameRow, docInfoLabel])
        textStack.axis = .vertical
        textStack.spacing = 2

        let row = UIStackView(arrangedSubviews: [textStack, dateLabel])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 8

        row.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 10),
            row.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -10),
            row.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            row.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(with item: ScanHistoryItem) {
        nameLabel.text = item.displayName.isEmpty ? "Unknown" : item.displayName
        importedIcon.isHidden = !item.isImported
        importedIcon.accessibilityLabel = item.isImported ? "Imported" : nil

        var parts: [String] = []
        if !item.documentNumber.isEmpty { parts.append(item.documentNumber) }
        if !item.issuingState.isEmpty   { parts.append(item.issuingState) }
        docInfoLabel.text = parts.joined(separator: " · ")

        dateLabel.text = HistoryCell.dateFormatter.string(from: item.scannedAt)
    }

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "d MMM, HH:mm"
        return f
    }()
}

// MARK: - Section model

private struct HistorySection {
    let title: String
    var items: [ScanHistoryItem]
}

// MARK: - View Controller

final class HistoryViewController: UITableViewController {

    // Flat sorted list — source of truth for search and grouping.
    private var allItems: [ScanHistoryItem] = []
    // Currently displayed sections (date-grouped or search results).
    private var sections: [HistorySection] = []

    private let searchController = UISearchController(searchResultsController: nil)

    /// Invoked when the user taps the import button — the coordinator handles
    /// presenting the document picker and adding the result to history.
    var onImportTapped: (() -> Void)?

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Scan History"
        tableView.register(HistoryCell.self, forCellReuseIdentifier: HistoryCell.reuseID)
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 64
        setupSearch()
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            image: UIImage(systemName: "square.and.arrow.down"),
            style: .plain,
            target: self,
            action: #selector(importTapped)
        )
        navigationItem.rightBarButtonItem?.accessibilityLabel = "Import Document"
    }

    @objc private func importTapped() {
        onImportTapped?()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        allItems = ScanHistoryStore.shared.all()
        refreshDisplay()
    }

    // MARK: - Search setup

    private func setupSearch() {
        searchController.searchResultsUpdater = self
        searchController.obscuresBackgroundDuringPresentation = false
        searchController.searchBar.placeholder = "Name or document number"
        navigationItem.searchController = searchController
        navigationItem.hidesSearchBarWhenScrolling = true
        definesPresentationContext = true
    }

    // MARK: - Display refresh

    private func refreshDisplay() {
        let query = searchController.searchBar.text?.trimmingCharacters(in: .whitespaces) ?? ""
        if searchController.isActive && !query.isEmpty {
            let lower = query.lowercased()
            let filtered = allItems.filter {
                $0.displayName.lowercased().contains(lower) ||
                $0.documentNumber.lowercased().contains(lower)
            }
            sections = filtered.isEmpty ? [] : [HistorySection(title: "Results", items: filtered)]
        } else {
            sections = Self.group(allItems)
        }
        tableView.reloadData()
        updateEmptyState()
    }

    // MARK: - Grouping

    private static func group(_ items: [ScanHistoryItem]) -> [HistorySection] {
        let calendar = Calendar.current
        let startOfToday     = calendar.startOfDay(for: Date())
        let startOfYesterday = calendar.date(byAdding: .day, value: -1, to: startOfToday)!
        let startOfThisWeek  = calendar.date(byAdding: .day, value: -7, to: startOfToday)!

        var buckets: [(title: String, items: [ScanHistoryItem])] = [
            ("Today",     []),
            ("Yesterday", []),
            ("This Week", []),
            ("Older",     [])
        ]

        for item in items {  // already sorted newest-first by ScanHistoryStore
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

    // MARK: - Empty state

    private func updateEmptyState() {
        let isSearching = searchController.isActive &&
            !(searchController.searchBar.text?.trimmingCharacters(in: .whitespaces).isEmpty ?? true)

        if sections.isEmpty {
            let icon = UIImageView(image: UIImage(systemName: isSearching ? "magnifyingglass" : "clock.arrow.circlepath"))
            icon.tintColor = .tertiaryLabel
            icon.contentMode = .scaleAspectFit
            icon.translatesAutoresizingMaskIntoConstraints = false
            icon.widthAnchor.constraint(equalToConstant: 48).isActive = true
            icon.heightAnchor.constraint(equalToConstant: 48).isActive = true

            let title = UILabel()
            title.text = isSearching ? "No results" : "No scans yet"
            title.font = .preferredFont(forTextStyle: .headline)
            title.textColor = .secondaryLabel
            title.textAlignment = .center

            let subtitle = UILabel()
            subtitle.text = isSearching
                ? "Try a different name or document number."
                : "Scanned documents will appear here."
            subtitle.font = .preferredFont(forTextStyle: .subheadline)
            subtitle.textColor = .tertiaryLabel
            subtitle.textAlignment = .center
            subtitle.numberOfLines = 0

            let stack = UIStackView(arrangedSubviews: [icon, title, subtitle])
            stack.axis = .vertical
            stack.alignment = .center
            stack.spacing = 8
            stack.translatesAutoresizingMaskIntoConstraints = false

            let container = UIView()
            container.addSubview(stack)
            NSLayoutConstraint.activate([
                stack.centerXAnchor.constraint(equalTo: container.centerXAnchor),
                stack.centerYAnchor.constraint(equalTo: container.centerYAnchor),
                stack.leadingAnchor.constraint(greaterThanOrEqualTo: container.leadingAnchor, constant: 32),
                stack.trailingAnchor.constraint(lessThanOrEqualTo: container.trailingAnchor, constant: -32)
            ])

            tableView.backgroundView = container
        } else {
            tableView.backgroundView = nil
        }
    }

    // MARK: - Table view data source

    override func numberOfSections(in tableView: UITableView) -> Int {
        sections.count
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        sections[section].title
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        sections[section].items.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: HistoryCell.reuseID, for: indexPath) as! HistoryCell
        cell.configure(with: sections[indexPath.section].items[indexPath.row])
        return cell
    }

    override func tableView(_ tableView: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        guard editingStyle == .delete else { return }

        let item = sections[indexPath.section].items[indexPath.row]
        ScanHistoryStore.shared.delete(id: item.id)
        allItems.removeAll { $0.id == item.id }
        sections[indexPath.section].items.remove(at: indexPath.row)

        if sections[indexPath.section].items.isEmpty {
            sections.remove(at: indexPath.section)
            tableView.deleteSections(IndexSet(integer: indexPath.section), with: .automatic)
        } else {
            tableView.deleteRows(at: [indexPath], with: .automatic)
        }

        updateEmptyState()
    }

    // MARK: - Table view delegate

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let item = sections[indexPath.section].items[indexPath.row]
        let chip = ChipData(cborData: item.cborData, summary: nil, aaChallenge: item.aaChallenge, isSample: item.isSample, isImported: item.isImported)
        let vc = PassportViewController.display(chipData: chip)
        vc.title = item.displayName
        navigationController?.pushViewController(vc, animated: true)
    }
}

// MARK: - UISearchResultsUpdating

extension HistoryViewController: UISearchResultsUpdating {
    func updateSearchResults(for searchController: UISearchController) {
        refreshDisplay()
    }
}
