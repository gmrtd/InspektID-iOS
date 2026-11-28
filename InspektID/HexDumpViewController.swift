//
//  HexDumpViewController.swift
//  InspektID
//
//  Created by Oscar Sanderson on 30/7/26.
//

import UIKit

// Read-only hex + ASCII viewer for a raw byte blob (e.g. a data group's raw file
// contents), in the traditional 16-bytes-per-row `hexdump -C` layout. Each formatted
// line is wider than a phone screen in portrait, so the table sits in a horizontal
// UIScrollView (its own vertical scrolling stays with the table, not the outer one) —
// this is standard UIKit nested-scroll-view composition, not a custom gesture handler.
final class HexDumpViewController: UIViewController {
    private let data: Data
    private let lines: [String]

    let tableView = UITableView(frame: .zero, style: .plain)
    private let horizontalScrollView = UIScrollView()

    private static let reuseID = "HexLineCell"
    private static let font: UIFont = .monospacedSystemFont(ofSize: 13, weight: .regular)
    private static let horizontalInset: CGFloat = 12
    private static let verticalInset: CGFloat = 3

    init(title: String, data: Data) {
        self.data = data
        self.lines = HexDumpViewController.buildLines(from: data)
        super.init(nibName: nil, bundle: nil)
        self.title = title
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        navigationItem.largeTitleDisplayMode = .never

        tableView.register(HexLineCell.self, forCellReuseIdentifier: Self.reuseID)
        tableView.dataSource = self
        tableView.separatorStyle = .none
        tableView.backgroundColor = .clear
        tableView.rowHeight = ceil(Self.font.lineHeight) + Self.verticalInset * 2

        horizontalScrollView.alwaysBounceHorizontal = true
        horizontalScrollView.alwaysBounceVertical = false
        horizontalScrollView.showsVerticalScrollIndicator = false
        view.addSubview(horizontalScrollView)

        horizontalScrollView.addSubview(tableView)

        horizontalScrollView.translatesAutoresizingMaskIntoConstraints = false
        tableView.translatesAutoresizingMaskIntoConstraints = false

        let desiredWidth = tableView.widthAnchor.constraint(equalToConstant: Self.measuredContentWidth(for: lines))
        desiredWidth.priority = .defaultHigh
        let minWidth = tableView.widthAnchor.constraint(greaterThanOrEqualTo: horizontalScrollView.frameLayoutGuide.widthAnchor)

        NSLayoutConstraint.activate([
            horizontalScrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            horizontalScrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            horizontalScrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            horizontalScrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            tableView.topAnchor.constraint(equalTo: horizontalScrollView.contentLayoutGuide.topAnchor),
            tableView.bottomAnchor.constraint(equalTo: horizontalScrollView.contentLayoutGuide.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: horizontalScrollView.contentLayoutGuide.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: horizontalScrollView.contentLayoutGuide.trailingAnchor),
            tableView.heightAnchor.constraint(equalTo: horizontalScrollView.frameLayoutGuide.heightAnchor),
            desiredWidth,
            minWidth
        ])

        navigationItem.rightBarButtonItem = UIBarButtonItem(
            image: UIImage(systemName: "square.and.arrow.up"),
            style: .plain,
            target: self,
            action: #selector(shareTapped)
        )
    }

    // MARK: - Cell

    private final class HexLineCell: UITableViewCell {
        let label = UILabel()

        override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
            super.init(style: style, reuseIdentifier: reuseIdentifier)
            selectionStyle = .none
            backgroundColor = .clear
            label.font = HexDumpViewController.font
            label.textColor = .label
            label.numberOfLines = 1

            contentView.addSubview(label)
            label.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                label.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: HexDumpViewController.horizontalInset),
                label.trailingAnchor.constraint(lessThanOrEqualTo: contentView.trailingAnchor, constant: -HexDumpViewController.horizontalInset),
                label.topAnchor.constraint(equalTo: contentView.topAnchor, constant: HexDumpViewController.verticalInset),
                label.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -HexDumpViewController.verticalInset)
            ])
        }
        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    }

    // MARK: - Line formatting

    static func buildLines(from data: Data) -> [String] {
        guard !data.isEmpty else { return [] }
        let bytes = [UInt8](data)
        var lines: [String] = []
        lines.reserveCapacity((bytes.count + 15) / 16)

        // A short final row only needs its ASCII gutter padded to line up with
        // sibling rows when there are other rows to line up with.
        let padShortFinalRow = bytes.count > 16

        var offset = 0
        while offset < bytes.count {
            let end = min(offset + 16, bytes.count)
            lines.append(formatLine(bytes: bytes, offset: offset, end: end, padAscii: padShortFinalRow))
            offset = end
        }
        return lines
    }

    private static func formatLine(bytes: [UInt8], offset: Int, end: Int, padAscii: Bool) -> String {
        var hex = ""
        var ascii = ""
        for i in 0..<16 {
            let idx = offset + i
            if i == 8 { hex += " " }
            if idx < end {
                let byte = bytes[idx]
                hex += String(format: "%02X ", byte)
                ascii += (0x20...0x7E).contains(byte) ? String(UnicodeScalar(byte)) : "."
            } else {
                hex += "   "
                if padAscii { ascii += " " }
            }
        }
        return String(format: "%08X  ", offset) + hex + " " + ascii
    }

    // Every line is padded to the same fixed width (see `formatLine`), so measuring
    // one line gives the width needed for all of them.
    private static func measuredContentWidth(for lines: [String]) -> CGFloat {
        guard let sample = lines.first else { return 0 }
        let width = (sample as NSString).size(withAttributes: [.font: font]).width
        return ceil(width) + horizontalInset * 2
    }

    // MARK: - Sharing

    @objc private func shareTapped() {
        let allowed = CharacterSet.alphanumerics
        let sanitized = String((title ?? "raw").unicodeScalars.map { allowed.contains($0) ? Character($0) : "-" })
        guard let tempURL = try? TemporaryFiles.writeExport(data, filename: sanitized.appending(".bin")) else { return }
        let activity = UIActivityViewController(activityItems: [tempURL], applicationActivities: nil)
        activity.completionWithItemsHandler = { _, _, _, _ in TemporaryFiles.removeExport(tempURL) }
        activity.popoverPresentationController?.barButtonItem = navigationItem.rightBarButtonItem
        present(activity, animated: true)
    }
}

extension HexDumpViewController: UITableViewDataSource {
    func numberOfSections(in tableView: UITableView) -> Int { 1 }
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { lines.count }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        "\(data.count) byte\(data.count == 1 ? "" : "s")"
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: Self.reuseID, for: indexPath) as! HexLineCell
        cell.label.text = lines[indexPath.row]
        return cell
    }
}
