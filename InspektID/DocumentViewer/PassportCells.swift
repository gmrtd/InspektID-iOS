//
//  PassportCells.swift
//  InspektID
//

import UIKit

// MARK: - Cells

final class KeyValueCell: UITableViewCell {
    let keyLabel = UILabel()
    let valueLabel = UILabel()

    private static let monoValueFont: UIFont = {
        let base = UIFont.monospacedSystemFont(ofSize: UIFont.preferredFont(forTextStyle: .body).pointSize, weight: .regular)
        return UIFontMetrics(forTextStyle: .body).scaledFont(for: base)
    }()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setup()
    }
    required init?(coder: NSCoder) { super.init(coder: coder); setup() }

    private func setup() {
        selectionStyle = .none
        keyLabel.font = .preferredFont(forTextStyle: .body)
        keyLabel.textColor = .secondaryLabel
        keyLabel.numberOfLines = 0

        valueLabel.font = .preferredFont(forTextStyle: .body)
        valueLabel.textColor = .label
        valueLabel.numberOfLines = 0

        let stack = UIStackView(arrangedSubviews: [keyLabel, valueLabel])
        stack.axis = .horizontal
        stack.alignment = .top
        stack.spacing = 12

        contentView.addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: contentView.layoutMarginsGuide.topAnchor),
            stack.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: contentView.layoutMarginsGuide.bottomAnchor),
            // Fixed key column so values align into a consistent column across every row and section.
            keyLabel.widthAnchor.constraint(equalTo: contentView.widthAnchor, multiplier: 0.34)
        ])
    }

    func configure(key: String, value: String, monospaced: Bool = false) {
        keyLabel.text = key
        valueLabel.text = value
        valueLabel.font = monospaced ? KeyValueCell.monoValueFont : .preferredFont(forTextStyle: .body)
    }
}

final class TextCell: UITableViewCell {
    let titleLabel = UILabel()
    let bodyLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setup()
    }
    required init?(coder: NSCoder) { super.init(coder: coder); setup() }

    private func setup() {
        selectionStyle = .none
        titleLabel.font = .preferredFont(forTextStyle: .headline)
        titleLabel.textColor = .label
        bodyLabel.font = .preferredFont(forTextStyle: .body)
        bodyLabel.textColor = .secondaryLabel
        bodyLabel.numberOfLines = 0

        let stack = UIStackView(arrangedSubviews: [titleLabel, bodyLabel])
        stack.axis = .vertical
        stack.spacing = 4

        contentView.addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: contentView.layoutMarginsGuide.topAnchor),
            stack.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: contentView.layoutMarginsGuide.bottomAnchor)
        ])
    }

    func configure(title: String, text: String, lineBreakMode: NSLineBreakMode = .byCharWrapping) {
        titleLabel.text = title
        let para = NSMutableParagraphStyle()
        para.hyphenationFactor = 0
        para.lineBreakMode = lineBreakMode
        bodyLabel.attributedText = NSAttributedString(string: text, attributes: [
            .paragraphStyle: para,
            .font: UIFont.preferredFont(forTextStyle: .body),
            .foregroundColor: UIColor.secondaryLabel
        ])
    }
}

final class ImageRowCell: UITableViewCell {
    let titleLabel = UILabel()
    let imgView = UIImageView()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setup()
    }
    required init?(coder: NSCoder) { super.init(coder: coder); setup() }

    private func setup() {
        selectionStyle = .none
        titleLabel.font = .preferredFont(forTextStyle: .headline)
        titleLabel.textColor = .label

        imgView.contentMode = .scaleAspectFit
        imgView.layer.cornerRadius = 8
        imgView.layer.masksToBounds = true

        let stack = UIStackView(arrangedSubviews: [titleLabel, imgView])
        stack.axis = .vertical
        stack.spacing = 8

        contentView.addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        // Just below required: while self-sizing, the table can give the cell a provisional
        // height that leaves the image more than 200pt. The bottom edge gives way instead
        // of the image's height limit (otherwise UIKit logs a conflict and breaks the limit).
        let bottom = stack.bottomAnchor.constraint(equalTo: contentView.layoutMarginsGuide.bottomAnchor)
        bottom.priority = .required - 1
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: contentView.layoutMarginsGuide.topAnchor),
            stack.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),
            bottom,
            imgView.heightAnchor.constraint(greaterThanOrEqualToConstant: 140),
            imgView.heightAnchor.constraint(lessThanOrEqualToConstant: 200)
        ])
    }

    func configure(title: String?, image: UIImage) {
        titleLabel.text = title
        titleLabel.isHidden = (title == nil)
        imgView.image = image
    }
}

final class LinkCell: UITableViewCell {
    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: .subtitle, reuseIdentifier: reuseIdentifier)
        accessoryType = .disclosureIndicator
        textLabel?.numberOfLines = 1
        detailTextLabel?.numberOfLines = 2
    }
    required init?(coder: NSCoder) { super.init(coder: coder) }

    func configure(title: String, subtitle: String?) {
        textLabel?.text = title
        detailTextLabel?.text = subtitle
    }
}

final class StatusCell: UITableViewCell {
    let iconView = UIImageView()
    let titleLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setup()
    }
    required init?(coder: NSCoder) { super.init(coder: coder); setup() }

    private func setup() {
        selectionStyle = .none

        iconView.contentMode = .center
        iconView.layer.cornerRadius = 15
        iconView.layer.masksToBounds = true
        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.setContentHuggingPriority(.required, for: .horizontal)

        titleLabel.numberOfLines = 0

        let stack = UIStackView(arrangedSubviews: [iconView, titleLabel])
        stack.axis = .horizontal
        stack.alignment = .center
        stack.spacing = 12

        contentView.addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: contentView.layoutMarginsGuide.topAnchor, constant: 3),
            stack.leadingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: contentView.layoutMarginsGuide.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: contentView.layoutMarginsGuide.bottomAnchor, constant: -3),
            iconView.widthAnchor.constraint(equalToConstant: 30),
            iconView.heightAnchor.constraint(equalToConstant: 30)
        ])
    }

    func configure(title: String, tone: SecurityTone, emphasized: Bool, showsDisclosure: Bool) {
        let iconConfig = UIImage.SymbolConfiguration(pointSize: 15, weight: .semibold)
        iconView.image = UIImage(systemName: tone.symbolName, withConfiguration: iconConfig)
        iconView.tintColor = tone.color
        iconView.backgroundColor = tone.color.withAlphaComponent(0.12)

        titleLabel.text = title
        titleLabel.font = .preferredFont(forTextStyle: emphasized ? .headline : .body)
        titleLabel.textColor = .label

        accessoryType = showsDisclosure ? .disclosureIndicator : .none
    }
}
