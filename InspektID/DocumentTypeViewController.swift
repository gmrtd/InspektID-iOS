//
//  DocumentTypeViewController.swift
//  InspektID
//

import UIKit

/// Prompts the user to choose how they want to authenticate their document:
/// scan the MRZ data strip (passports and ID cards) or enter the 6-digit CAN
/// printed on the front of an identity card.
final class DocumentTypeViewController: UIViewController {

    var onScanMRZ:  (() -> Void)?
    var onEnterCAN: (() -> Void)?

    // MARK: - View

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Choose Method"
        view.backgroundColor = .systemBackground
        buildLayout()
    }

    // MARK: - Layout

    private func buildLayout() {
        // Icon
        let iconConfig = UIImage.SymbolConfiguration(pointSize: 52, weight: .thin)
        let iconView = UIImageView(image: UIImage(systemName: "doc.text.viewfinder",
                                                  withConfiguration: iconConfig))
        iconView.tintColor = .tintColor
        iconView.contentMode = .scaleAspectFit

        // Heading
        let heading = UILabel()
        heading.text = "How would you like\nto unlock your document?"
        heading.font = UIFont.preferredFont(forTextStyle: .title3).withTraits(.traitBold)
        heading.textAlignment = .center
        heading.numberOfLines = 0
        heading.adjustsFontForContentSizeCategory = true

        // Subheading
        let subheading = UILabel()
        subheading.text = "Choose based on the document you have."
        subheading.font = .preferredFont(forTextStyle: .subheadline)
        subheading.textColor = .secondaryLabel
        subheading.textAlignment = .center
        subheading.numberOfLines = 0
        subheading.adjustsFontForContentSizeCategory = true

        // Option cards
        let mrzCard = buildOptionCard(
            systemImage: "camera.fill",
            title: "Scan data strip",
            tag: "Passports & most ID cards",
            body: "Point your camera at the two or three lines of text on the data strip.",
            action: #selector(mrzTapped)
        )

        let canCard = buildOptionCard(
            systemImage: "keyboard",
            title: "Enter CAN",
            tag: "ID cards with a 6-digit number on the front",
            body: "Type the Card Access Number printed on the front of your ID card.",
            action: #selector(canTapped)
        )

        // Main stack
        let stack = UIStackView(arrangedSubviews: [
            iconView, heading, subheading, mrzCard, canCard
        ])
        stack.axis = .vertical
        stack.alignment = .fill
        stack.spacing = 16
        stack.setCustomSpacing(4, after: iconView)
        stack.setCustomSpacing(24, after: subheading)
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
            stack.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -20),
            stack.topAnchor.constraint(greaterThanOrEqualTo: view.safeAreaLayoutGuide.topAnchor, constant: 24),
        ])
    }

    private func buildOptionCard(systemImage: String,
                                 title: String,
                                 tag: String,
                                 body: String,
                                 action: Selector) -> UIView {
        let iconConfig = UIImage.SymbolConfiguration(pointSize: 22, weight: .medium)
        let iconView = UIImageView(image: UIImage(systemName: systemImage, withConfiguration: iconConfig))
        iconView.tintColor = .tintColor
        iconView.contentMode = .center
        iconView.setContentHuggingPriority(.required, for: .horizontal)
        iconView.setContentCompressionResistancePriority(.required, for: .horizontal)
        iconView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            iconView.widthAnchor.constraint(equalToConstant: 36),
        ])

        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = .preferredFont(forTextStyle: .headline)
        titleLabel.numberOfLines = 0

        // Pill badge — answers "is this for my document?" before the user reads the body.
        let tagLabel = UILabel()
        tagLabel.text = tag
        tagLabel.font = .preferredFont(forTextStyle: .caption1)
        tagLabel.textColor = view.tintColor
        tagLabel.adjustsFontForContentSizeCategory = true
        tagLabel.translatesAutoresizingMaskIntoConstraints = false

        let tagPill = UIView()
        tagPill.backgroundColor = view.tintColor.withAlphaComponent(0.10)
        tagPill.layer.cornerRadius = 5
        tagPill.translatesAutoresizingMaskIntoConstraints = false
        tagPill.addSubview(tagLabel)
        NSLayoutConstraint.activate([
            tagLabel.topAnchor.constraint(equalTo: tagPill.topAnchor, constant: 3),
            tagLabel.bottomAnchor.constraint(equalTo: tagPill.bottomAnchor, constant: -3),
            tagLabel.leadingAnchor.constraint(equalTo: tagPill.leadingAnchor, constant: 7),
            tagLabel.trailingAnchor.constraint(equalTo: tagPill.trailingAnchor, constant: -7),
        ])

        // Wrap in a left-aligned row so the pill doesn't stretch full width.
        let tagRow = UIStackView(arrangedSubviews: [tagPill, UIView()])
        tagRow.axis = .horizontal

        let bodyLabel = UILabel()
        bodyLabel.text = body
        bodyLabel.font = .preferredFont(forTextStyle: .subheadline)
        bodyLabel.textColor = .secondaryLabel
        bodyLabel.numberOfLines = 0

        let textStack = UIStackView(arrangedSubviews: [titleLabel, tagRow, bodyLabel])
        textStack.axis = .vertical
        textStack.spacing = 6
        textStack.setCustomSpacing(4, after: tagRow)

        let chevron = UIImageView(image: UIImage(systemName: "chevron.right",
                                                  withConfiguration: UIImage.SymbolConfiguration(
                                                      pointSize: 13, weight: .semibold)))
        chevron.tintColor = .tertiaryLabel
        chevron.contentMode = .center
        chevron.setContentHuggingPriority(.required, for: .horizontal)
        chevron.setContentCompressionResistancePriority(.required, for: .horizontal)

        let row = UIStackView(arrangedSubviews: [iconView, textStack, chevron])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 14
        row.isUserInteractionEnabled = false
        row.translatesAutoresizingMaskIntoConstraints = false

        let card = UIButton(type: .system)
        card.backgroundColor = .secondarySystemBackground
        card.layer.cornerRadius = 14
        card.addTarget(self, action: action, for: .touchUpInside)

        card.addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: card.topAnchor, constant: 16),
            row.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -16),
            row.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            row.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),
        ])

        // Highlight on tap
        card.addAction(UIAction { [weak card] _ in card?.flashHighlight() }, for: .touchDown)

        return card
    }

    // MARK: - Actions

    @objc private func mrzTapped() {
        AppAnalytics.log("auth_method_chosen", ["method": "mrz"])
        onScanMRZ?()
    }

    @objc private func canTapped() {
        AppAnalytics.log("auth_method_chosen", ["method": "can"])
        onEnterCAN?()
    }
}

// MARK: - UIFont helper

private extension UIFont {
    func withTraits(_ traits: UIFontDescriptor.SymbolicTraits) -> UIFont {
        guard let descriptor = fontDescriptor.withSymbolicTraits(traits) else { return self }
        return UIFont(descriptor: descriptor, size: 0)
    }
}

private extension UIView {
    /// Briefly dims the view to acknowledge a tap.
    func flashHighlight() {
        UIView.animate(withDuration: 0.1) {
            self.alpha = 0.6
        } completion: { _ in
            UIView.animate(withDuration: 0.15) { self.alpha = 1 }
        }
    }
}
