//
//  PassportViewController.swift
//  InspektID
//

import GmrtdKit
import UIKit

// - Supports sections
// - Row types: key/value, short/long text, image, and disclosure rows that push a detail screen
// - Self-sizing cells, Dynamic Type, Auto Layout
// - Zero external dependencies

// MARK: - View Controllers

final class PassportViewController: UITableViewController {
    private var sections: [PassportSection] = []

    enum Reuse {
        static let keyValue = "KeyValueCell"
        static let text = "TextCell"
        static let image = "ImageRowCell"
        static let link = "LinkCell"
        static let status = "StatusCell"
    }

    convenience init(sections: [PassportSection]) {
        self.init(style: .insetGrouped)
        self.sections = sections
        self.title = "Document"
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        tableView.register(KeyValueCell.self, forCellReuseIdentifier: Reuse.keyValue)
        tableView.register(TextCell.self, forCellReuseIdentifier: Reuse.text)
        tableView.register(ImageRowCell.self, forCellReuseIdentifier: Reuse.image)
        tableView.register(LinkCell.self, forCellReuseIdentifier: Reuse.link)
        tableView.register(StatusCell.self, forCellReuseIdentifier: Reuse.status)
        tableView.estimatedRowHeight = 60
        tableView.rowHeight = UITableView.automaticDimension
    }

    override func numberOfSections(in tableView: UITableView) -> Int { sections.count }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? { sections[section].title }
    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? { sections[section].footer }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { sections[section].rows.count }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let row = sections[indexPath.section].rows[indexPath.row]
        switch row.kind {
        case let .keyValue(key, value):
            let cell = tableView.dequeueReusableCell(withIdentifier: Reuse.keyValue, for: indexPath) as! KeyValueCell
            cell.configure(key: key, value: value)
            return cell

        case let .monoKeyValue(key, value):
            let cell = tableView.dequeueReusableCell(withIdentifier: Reuse.keyValue, for: indexPath) as! KeyValueCell
            cell.configure(key: key, value: value, monospaced: true)
            return cell

        case let .shortText(title, text):
            let cell = tableView.dequeueReusableCell(withIdentifier: Reuse.text, for: indexPath) as! TextCell
            cell.configure(title: title, text: text, lineBreakMode: .byWordWrapping)
            return cell

        case let .longText(title, text):
            let cell = tableView.dequeueReusableCell(withIdentifier: Reuse.text, for: indexPath) as! TextCell
            cell.configure(title: title, text: text)
            return cell

        case let .image(title, image):
            let cell = tableView.dequeueReusableCell(withIdentifier: Reuse.image, for: indexPath) as! ImageRowCell
            cell.configure(title: title, image: image)
            return cell

        case let .link(title, subtitle, _):
            let cell = tableView.dequeueReusableCell(withIdentifier: Reuse.link, for: indexPath) as! LinkCell
            cell.configure(title: title, subtitle: subtitle)
            return cell

        case let .status(title, tone, emphasized, detail):
            let cell = tableView.dequeueReusableCell(withIdentifier: Reuse.status, for: indexPath) as! StatusCell
            cell.configure(title: title, tone: tone, emphasized: emphasized, showsDisclosure: detail != nil)
            return cell
        }
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let row = sections[indexPath.section].rows[indexPath.row]
        switch row.kind {
        case let .link(_, _, detail):
            let vc = DetailViewController(detail)
            navigationController?.pushViewController(vc, animated: true)
        case let .longText(title, text):
            let vc = DetailViewController(.text(title: title, body: text))
            navigationController?.pushViewController(vc, animated: true)
        case let .image(title, image):
            let vc = DetailViewController(.image(title: title ?? "Image", image: image))
            navigationController?.pushViewController(vc, animated: true)
        case let .status(_, _, _, detail):
            guard let detail else { return }
            let vc = DetailViewController(detail)
            navigationController?.pushViewController(vc, animated: true)
        default:
            break
        }
    }
}

final class DetailViewController: UIViewController {
    private let content: PassportRow.DetailContent
    private var tableDataSource: UITableViewDataSource? // retain DS so it isn’t deallocated

    init(_ content: PassportRow.DetailContent) {
        self.content = content
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground

        switch content {
        case let .text(heading, body):
            self.title = heading.isEmpty ? "Detail" : heading
            let textView = UITextView()
            textView.isEditable = false
            textView.adjustsFontForContentSizeCategory = true
            textView.font = .preferredFont(forTextStyle: .body)
            textView.layoutManager.hyphenationFactor = 0
            textView.text = body
            textView.textContainerInset = UIEdgeInsets(top: 16, left: 16, bottom: 16, right: 16)
            view.addSubview(textView)
            textView.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([
                textView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
                textView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
                textView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
                textView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
            ])

        case let .image(title, image):
            self.title = title
            let imageView = UIImageView(image: image)
            imageView.contentMode = .scaleAspectFit
            imageView.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(imageView)
            NSLayoutConstraint.activate([
                imageView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 16),
                imageView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 16),
                imageView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
                imageView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -16)
            ])

        case let .keyValues(title, items):
            self.title = title
            let table = UITableView(frame: .zero, style: .insetGrouped)
            table.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(table)
            NSLayoutConstraint.activate([
                table.topAnchor.constraint(equalTo: view.topAnchor),
                table.leadingAnchor.constraint(equalTo: view.leadingAnchor),
                table.trailingAnchor.constraint(equalTo: view.trailingAnchor),
                table.bottomAnchor.constraint(equalTo: view.bottomAnchor)
            ])
            table.register(KeyValueCell.self, forCellReuseIdentifier: "kv")
            let ds = SimpleKVDataSource(items: items, reuseID: "kv")
            table.dataSource = ds
            self.tableDataSource = ds // retain
            table.rowHeight = UITableView.automaticDimension
            table.estimatedRowHeight = 44

        case let .sections(title, sections):
            self.title = title
            let vc = PassportViewController(sections: sections)
            addChild(vc)
            vc.view.frame = view.bounds
            vc.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            view.addSubview(vc.view)
            vc.didMove(toParent: self)

        case let .hexDump(title, data):
            self.title = title
            let vc = HexDumpViewController(title: title, data: data)
            addChild(vc)
            vc.view.frame = view.bounds
            vc.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            view.addSubview(vc.view)
            vc.didMove(toParent: self)
            navigationItem.rightBarButtonItem = vc.navigationItem.rightBarButtonItem
        }
    }

    // Simple table datasource for key-value detail
    private final class SimpleKVDataSource: NSObject, UITableViewDataSource {
        let items: [(String, String)]
        let reuseID: String
        init(items: [(String, String)], reuseID: String) { self.items = items; self.reuseID = reuseID }
        func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { items.count }
        func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
            let cell = tableView.dequeueReusableCell(withIdentifier: reuseID, for: indexPath) as! KeyValueCell
            let (k,v) = items[indexPath.row]
            cell.configure(key: k, value: v)
            return cell
        }
    }
}

extension PassportViewController {
    static func display(chipData: ChipData) -> UIViewController {
        return DocumentViewerViewController(chipData: chipData)
    }
}
