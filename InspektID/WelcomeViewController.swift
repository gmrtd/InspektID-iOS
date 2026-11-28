//
//  WelcomeViewController.swift
//  InspektID
//

import UIKit
import AVFoundation

final class WelcomeViewController: UIViewController {

    /// Called when the user taps "Get Started". The coordinator sets this to
    /// continue the passport flow (camera permission check → MRZ scan).
    var onGetStarted: (() -> Void)?

    /// Called when the user taps the back button. Falls back to popping the
    /// navigation stack if not set.
    var onBack: (() -> Void)?

    // MARK: - View

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        buildLayout()
        addBackButton()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(true, animated: animated)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    // MARK: - Layout

    private func buildLayout() {
        let scrollView = UIScrollView()
        scrollView.alwaysBounceVertical = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        let content = UIStackView()
        content.axis      = .vertical
        content.spacing   = 0
        content.alignment = .fill
        content.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(content)

        // ── Illustration ──────────────────────────────────────────────────────
        content.addArrangedSubview(makeIllustration())
        content.setCustomSpacing(28, after: content.arrangedSubviews.last!)

        // ── Title ─────────────────────────────────────────────────────────────
        let title = UILabel()
        title.text          = "Scan your document\nin two quick steps"
        title.font          = UIFont.preferredFont(forTextStyle: .title2)
            .withTraits(.traitBold)
        title.textAlignment = .center
        title.numberOfLines = 0
        content.addArrangedSubview(title)
        content.setCustomSpacing(24, after: title)

        // ── Divider ───────────────────────────────────────────────────────────
        content.addArrangedSubview(makeDivider())
        content.setCustomSpacing(24, after: content.arrangedSubviews.last!)

        // ── Step rows ─────────────────────────────────────────────────────────
        content.addArrangedSubview(makeStepRow(
            systemImage: "camera.fill",
            title: "Unlock your document",
            body: "Scan the MRZ data strip with your camera, or enter the CAN from your identity card"
        ))
        content.setCustomSpacing(20, after: content.arrangedSubviews.last!)

        content.addArrangedSubview(makeStepRow(
            systemImage: "wave.3.right",
            title: "Read the chip",
            body: "Rest the top of your phone on the back of your document"
        ))
        content.setCustomSpacing(24, after: content.arrangedSubviews.last!)

        // ── Divider ───────────────────────────────────────────────────────────
        content.addArrangedSubview(makeDivider())
        content.setCustomSpacing(20, after: content.arrangedSubviews.last!)

        // ── Trust footer ──────────────────────────────────────────────────────
        content.addArrangedSubview(makeTrustFooter())
        content.setCustomSpacing(32, after: content.arrangedSubviews.last!)

        // ── CTA button ────────────────────────────────────────────────────────
        let button = makeGetStartedButton()
        content.addArrangedSubview(button)
        content.setCustomSpacing(0, after: button)

        // Constraints
        let margin: CGFloat = 24
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            content.topAnchor.constraint(equalTo: scrollView.topAnchor, constant: 40),
            content.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor, constant: margin),
            content.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor, constant: -margin),
            content.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor, constant: -32),
            content.widthAnchor.constraint(equalTo: scrollView.widthAnchor, constant: -margin * 2),
        ])
    }

    // MARK: - Sub-builders

    private func makeIllustration() -> UIView {
        // SF Symbols fallback: passport icon + phone icon side by side
        let passportIcon = UIImageView(image: UIImage(systemName: "doc.text.fill"))
        passportIcon.tintColor     = .systemBlue
        passportIcon.contentMode   = .scaleAspectFit
        passportIcon.preferredSymbolConfiguration =
            UIImage.SymbolConfiguration(pointSize: 52, weight: .regular)

        let phoneIcon = UIImageView(image: UIImage(systemName: "iphone"))
        phoneIcon.tintColor     = UIColor.secondaryLabel
        phoneIcon.contentMode   = .scaleAspectFit
        phoneIcon.preferredSymbolConfiguration =
            UIImage.SymbolConfiguration(pointSize: 52, weight: .regular)

        let row = UIStackView(arrangedSubviews: [passportIcon, phoneIcon])
        row.axis      = .horizontal
        row.spacing   = 20
        row.alignment = .center
        row.distribution = .fillEqually

        // Wrap in a fixed-height container so the stack doesn't stretch
        let container = UIView()
        container.translatesAutoresizingMaskIntoConstraints = false
        row.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(row)
        NSLayoutConstraint.activate([
            container.heightAnchor.constraint(equalToConstant: 100),
            row.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            row.centerYAnchor.constraint(equalTo: container.centerYAnchor),
        ])
        return container
    }

    private func makeDivider() -> UIView {
        let v = UIView()
        v.backgroundColor = .systemGray5
        v.translatesAutoresizingMaskIntoConstraints = false
        v.heightAnchor.constraint(equalToConstant: 1).isActive = true
        return v
    }

    private func makeStepRow(systemImage: String, title: String, body: String) -> UIView {
        // Icon badge: circle with tinted background
        let iconConfig = UIImage.SymbolConfiguration(pointSize: 18, weight: .semibold)
        let iconImage  = UIImage(systemName: systemImage, withConfiguration: iconConfig)

        let iconView = UIImageView(image: iconImage)
        iconView.tintColor   = .systemBlue
        iconView.contentMode = .center
        iconView.backgroundColor = UIColor.systemBlue.withAlphaComponent(0.12)
        iconView.layer.cornerRadius = 18
        iconView.layer.masksToBounds = true
        iconView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            iconView.widthAnchor.constraint(equalToConstant: 36),
            iconView.heightAnchor.constraint(equalToConstant: 36),
        ])

        // Text block
        let titleLabel = UILabel()
        titleLabel.text          = title
        titleLabel.font          = .preferredFont(forTextStyle: .headline)
        titleLabel.numberOfLines = 0

        let bodyLabel = UILabel()
        bodyLabel.text          = body
        bodyLabel.font          = .preferredFont(forTextStyle: .body)
        bodyLabel.textColor     = .secondaryLabel
        bodyLabel.numberOfLines = 0

        let textStack = UIStackView(arrangedSubviews: [titleLabel, bodyLabel])
        textStack.axis    = .vertical
        textStack.spacing = 4

        let row = UIStackView(arrangedSubviews: [iconView, textStack])
        row.axis      = .horizontal
        row.spacing   = 16
        row.alignment = .top
        return row
    }

    private func makeTrustFooter() -> UIView {
        let lockConfig = UIImage.SymbolConfiguration(pointSize: 13, weight: .semibold)
        let lockIcon   = UIImageView(image: UIImage(systemName: "lock.fill",
                                                    withConfiguration: lockConfig))
        lockIcon.tintColor   = .systemGreen
        lockIcon.contentMode = .scaleAspectFit
        lockIcon.setContentHuggingPriority(.required, for: .horizontal)

        let label = UILabel()
        label.text          = "Your document data stays on your device and its backups unless you choose to share it"
        label.font          = .preferredFont(forTextStyle: .footnote)
        label.textColor     = .secondaryLabel
        label.numberOfLines = 0

        let inner = UIStackView(arrangedSubviews: [lockIcon, label])
        inner.axis      = .horizontal
        inner.spacing   = 8
        inner.alignment = .top
        inner.translatesAutoresizingMaskIntoConstraints = false

        let box = UIView()
        box.backgroundColor    = UIColor.systemGreen.withAlphaComponent(0.06)
        box.layer.cornerRadius = 8
        box.layer.borderColor  = UIColor.systemGreen.withAlphaComponent(0.20).cgColor
        box.layer.borderWidth  = 1
        box.addSubview(inner)
        NSLayoutConstraint.activate([
            inner.topAnchor.constraint(equalTo: box.topAnchor, constant: 12),
            inner.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 14),
            inner.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -14),
            inner.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -12),
        ])
        return box
    }

    private func makeGetStartedButton() -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle("Get Started", for: .normal)
        button.titleLabel?.font  = .preferredFont(forTextStyle: .headline)
        button.backgroundColor   = .systemBlue
        button.setTitleColor(.white, for: .normal)
        button.layer.cornerRadius = 12
        button.translatesAutoresizingMaskIntoConstraints = false
        button.heightAnchor.constraint(equalToConstant: 52).isActive = true
        button.addTarget(self, action: #selector(getStartedTapped), for: .touchUpInside)
        return button
    }

    private func addBackButton() {
        let config = UIImage.SymbolConfiguration(pointSize: 17, weight: .semibold)
        let image  = UIImage(systemName: "chevron.left", withConfiguration: config)

        let button = UIButton(type: .system)
        button.setImage(image, for: .normal)
        button.tintColor = .label
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addTarget(self, action: #selector(backTapped), for: .touchUpInside)
        view.addSubview(button)

        NSLayoutConstraint.activate([
            button.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            button.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 16),
            button.widthAnchor.constraint(equalToConstant: 44),
            button.heightAnchor.constraint(equalToConstant: 44),
        ])
    }

    // MARK: - Actions

    @objc private func backTapped() {
        if let onBack {
            onBack()
        } else {
            navigationController?.popViewController(animated: true)
        }
    }

    @objc private func getStartedTapped() {
        onGetStarted?()
    }
}

// MARK: - UserDefaults keys

extension UserDefaults {
    private static let extendedLengthKey             = "extendedLengthEnabled"
    private static let skipPaceKey                   = "skipPaceEnabled"
    private static let skipImagesKey                 = "skipImagesEnabled"
    private static let disablePacePollingKey         = "disablePacePollingEnabled"
    private static let allowBacFallbackOnPaceErrorKey = "allowBacFallbackOnPaceErrorEnabled"
    private static let requireAuthenticDocumentKey   = "requireAuthenticDocumentEnabled"

    static var extendedLengthEnabled: Bool {
        get {
            // Default true — only false if the user has explicitly disabled it.
            guard standard.object(forKey: extendedLengthKey) != nil else { return true }
            return standard.bool(forKey: extendedLengthKey)
        }
        set { standard.set(newValue, forKey: extendedLengthKey) }
    }

    static var skipPaceEnabled: Bool {
        get { standard.bool(forKey: skipPaceKey) }
        set { standard.set(newValue, forKey: skipPaceKey) }
    }

    static var skipImagesEnabled: Bool {
        get { standard.bool(forKey: skipImagesKey) }
        set { standard.set(newValue, forKey: skipImagesKey) }
    }

    static var disablePacePollingEnabled: Bool {
        get { standard.bool(forKey: disablePacePollingKey) }
        set { standard.set(newValue, forKey: disablePacePollingKey) }
    }

    static var allowBacFallbackOnPaceErrorEnabled: Bool {
        get { standard.bool(forKey: allowBacFallbackOnPaceErrorKey) }
        set { standard.set(newValue, forKey: allowBacFallbackOnPaceErrorKey) }
    }

    static var requireAuthenticDocumentEnabled: Bool {
        get { standard.bool(forKey: requireAuthenticDocumentKey) }
        set { standard.set(newValue, forKey: requireAuthenticDocumentKey) }
    }
}

// MARK: - UIFont helpers

private extension UIFont {
    func withTraits(_ traits: UIFontDescriptor.SymbolicTraits) -> UIFont {
        guard let descriptor = fontDescriptor.withSymbolicTraits(traits) else { return self }
        return UIFont(descriptor: descriptor, size: 0)
    }
}
