//
//  CameraPermissionPrimerViewController.swift
//  InspektID
//

import UIKit
import AVFoundation

final class CameraPermissionPrimerViewController: UIViewController {

    /// Called on the main thread when the user grants camera access.
    var onGranted: (() -> Void)?
    /// Called on the main thread when the user denies camera access.
    var onDenied: (() -> Void)?

    // MARK: - View

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        buildLayout()
    }

    // MARK: - Layout

    private func buildLayout() {
        let stack = UIStackView()
        stack.axis      = .vertical
        stack.spacing   = 0
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)

        // ── Camera icon ───────────────────────────────────────────────────────
        stack.addArrangedSubview(makeCameraIcon())
        stack.setCustomSpacing(28, after: stack.arrangedSubviews.last!)

        // ── Title ─────────────────────────────────────────────────────────────
        let title = UILabel()
        title.text          = "Allow camera access"
        title.font          = UIFont.preferredFont(forTextStyle: .title2)
            .withTraits(.traitBold)
        title.textAlignment = .center
        title.numberOfLines = 0
        stack.addArrangedSubview(title)
        stack.setCustomSpacing(20, after: title)

        // ── Divider ───────────────────────────────────────────────────────────
        stack.addArrangedSubview(makeDivider())
        stack.setCustomSpacing(20, after: stack.arrangedSubviews.last!)

        // ── Body ──────────────────────────────────────────────────────────────
        let body = UILabel()
        body.text          = "We use the camera to read the MRZ — the text strip at the bottom of your document's data page."
        body.font          = .preferredFont(forTextStyle: .body)
        body.textColor     = .secondaryLabel
        body.textAlignment = .center
        body.numberOfLines = 0
        stack.addArrangedSubview(body)
        stack.setCustomSpacing(20, after: body)

        // ── Note box ──────────────────────────────────────────────────────────
        stack.addArrangedSubview(makeNoteBox())
        stack.setCustomSpacing(36, after: stack.arrangedSubviews.last!)

        // ── CTA button ────────────────────────────────────────────────────────
        let button = makeAllowButton()
        stack.addArrangedSubview(button)

        // Constraints — centred vertically, fixed horizontal margins
        let margin: CGFloat = 24
        NSLayoutConstraint.activate([
            stack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            stack.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor,
                                           constant: margin - 8),
            stack.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor,
                                            constant: -(margin - 8)),
            button.leadingAnchor.constraint(equalTo: stack.leadingAnchor),
            button.trailingAnchor.constraint(equalTo: stack.trailingAnchor),
        ])
    }

    // MARK: - Sub-builders

    private func makeCameraIcon() -> UIView {
        let diameter: CGFloat = 108
        let container = UIView()
        container.backgroundColor    = UIColor.systemBlue.withAlphaComponent(0.10)
        container.layer.cornerRadius = diameter / 2
        container.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            container.widthAnchor.constraint(equalToConstant: diameter),
            container.heightAnchor.constraint(equalToConstant: diameter),
        ])

        let config    = UIImage.SymbolConfiguration(pointSize: 40, weight: .regular)
        let iconView  = UIImageView(image: UIImage(systemName: "camera.fill",
                                                   withConfiguration: config))
        iconView.tintColor   = .systemBlue
        iconView.contentMode = .scaleAspectFit
        iconView.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(iconView)
        NSLayoutConstraint.activate([
            iconView.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: container.centerYAnchor),
        ])
        return container
    }

    private func makeDivider() -> UIView {
        let v = UIView()
        v.backgroundColor = .systemGray5
        v.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            v.heightAnchor.constraint(equalToConstant: 1),
            v.widthAnchor.constraint(equalToConstant: 240),
        ])
        return v
    }

    private func makeNoteBox() -> UIView {
        let iconConfig = UIImage.SymbolConfiguration(pointSize: 14, weight: .regular)
        let iconView   = UIImageView(image: UIImage(systemName: "camera.fill",
                                                    withConfiguration: iconConfig))
        iconView.tintColor   = .systemBlue
        iconView.contentMode = .scaleAspectFit
        iconView.setContentHuggingPriority(.required, for: .horizontal)

        let label       = UILabel()
        label.text      = "Camera images are processed in memory."
        label.font      = .preferredFont(forTextStyle: .subheadline)
        label.textColor = .systemBlue
        label.numberOfLines = 0

        let inner = UIStackView(arrangedSubviews: [iconView, label])
        inner.axis      = .horizontal
        inner.spacing   = 8
        inner.alignment = .center
        inner.translatesAutoresizingMaskIntoConstraints = false

        let box = UIView()
        box.backgroundColor    = UIColor.systemBlue.withAlphaComponent(0.08)
        box.layer.cornerRadius = 8
        box.layer.borderColor  = UIColor.systemBlue.withAlphaComponent(0.20).cgColor
        box.layer.borderWidth  = 1
        box.addSubview(inner)
        NSLayoutConstraint.activate([
            inner.topAnchor.constraint(equalTo: box.topAnchor, constant: 10),
            inner.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 16),
            inner.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -16),
            inner.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -10),
        ])
        return box
    }

    private func makeAllowButton() -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle("Continue", for: .normal)
        button.titleLabel?.font  = .preferredFont(forTextStyle: .headline)
        button.backgroundColor   = .systemBlue
        button.setTitleColor(.white, for: .normal)
        button.layer.cornerRadius = 12
        button.translatesAutoresizingMaskIntoConstraints = false
        button.heightAnchor.constraint(equalToConstant: 52).isActive = true
        button.addTarget(self, action: #selector(allowTapped), for: .touchUpInside)
        return button
    }

    // MARK: - Actions

    @objc private func allowTapped() {
        AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
            DispatchQueue.main.async {
                if granted { self?.onGranted?() }
                else       { self?.onDenied?() }
            }
        }
    }
}

// MARK: - UIFont helpers

private extension UIFont {
    func withTraits(_ traits: UIFontDescriptor.SymbolicTraits) -> UIFont {
        guard let descriptor = fontDescriptor.withSymbolicTraits(traits) else { return self }
        return UIFont(descriptor: descriptor, size: 0)
    }
}
