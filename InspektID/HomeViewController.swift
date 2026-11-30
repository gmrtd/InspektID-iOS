//
//  HomeViewController.swift
//  InspektID
//

import UIKit

final class HomeViewController: UIViewController {
    var onStartPassportFlow: (() -> Void)?
    var onTrySample: (() -> Void)?
    var onShowHistory: (() -> Void)?
    var onShowSettings: (() -> Void)?

    // MARK: - Subviews (need references for refresh)

    private var scanButton: UIButton!
    private let capabilityLabel = UILabel()
    private let recentScansCard = UIView()
    private let recentScansRowStack = UIStackView()
    private let logoView = AnimatedLogoView()
    private let scrollView = UIScrollView()

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Inspekt.ID"
        view.backgroundColor = .systemBackground
        setupNavBar()
        setupLayout()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        refreshCapabilities()
        refreshRecentScans()
        logoView.startAnimating()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        logoView.stopAnimating()
    }

    // MARK: - Nav bar

    private func setupNavBar() {
        navigationItem.leftBarButtonItem = UIBarButtonItem(
            image: UIImage(systemName: "gearshape"),
            style: .plain,
            target: self,
            action: #selector(settingsTapped)
        )
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            image: UIImage(systemName: "clock.arrow.circlepath"),
            style: .plain,
            target: self,
            action: #selector(historyTapped)
        )
        navigationItem.rightBarButtonItem?.accessibilityLabel = "Scan History"
    }

    // MARK: - Layout

    private func setupLayout() {
        // Animated logo, centered inside a full-width container so it sits at a fixed
        // size regardless of the stack's `.fill` alignment (which otherwise stretches
        // arranged subviews to the stack's full width).
        logoView.translatesAutoresizingMaskIntoConstraints = false
        let logoContainer = UIView()
        logoContainer.translatesAutoresizingMaskIntoConstraints = false
        logoContainer.addSubview(logoView)
        NSLayoutConstraint.activate([
            logoView.widthAnchor.constraint(equalToConstant: 84),
            logoView.heightAnchor.constraint(equalToConstant: 84),
            logoView.centerXAnchor.constraint(equalTo: logoContainer.centerXAnchor),
            logoView.topAnchor.constraint(equalTo: logoContainer.topAnchor),
            logoView.bottomAnchor.constraint(equalTo: logoContainer.bottomAnchor)
        ])

        // Title
        let titleLabel = UILabel()
        titleLabel.text = "Scan your document"
        let baseDescriptor = UIFontDescriptor.preferredFontDescriptor(withTextStyle: .title2)
        let boldDescriptor = baseDescriptor.withSymbolicTraits(.traitBold) ?? baseDescriptor
        titleLabel.font = UIFont(descriptor: boldDescriptor, size: 0)
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 0

        // Capability warning (shown only when hardware is missing)
        capabilityLabel.font = .preferredFont(forTextStyle: .subheadline)
        capabilityLabel.textColor = .systemOrange
        capabilityLabel.numberOfLines = 0
        capabilityLabel.textAlignment = .center
        capabilityLabel.isHidden = true

        // Primary scan button
        var btnConfig = UIButton.Configuration.filled()
        btnConfig.title = "Scan Document"
        btnConfig.image = UIImage(systemName: "doc.text.viewfinder")
        btnConfig.imagePadding = 8
        btnConfig.cornerStyle = .large
        btnConfig.buttonSize = .large
        scanButton = UIButton(configuration: btnConfig)
        scanButton.addTarget(self, action: #selector(go), for: .touchUpInside)

        // Recent scans card (built here; populated in viewWillAppear)
        buildRecentScansCard()

        // Main content stack
        let mainStack = UIStackView(arrangedSubviews: [
            logoContainer,
            titleLabel,
            capabilityLabel,
            scanButton
        ])
        if let onTrySample {
            var config = UIButton.Configuration.tinted()
            config.buttonSize = .large
            config.cornerStyle = .large
            let action = UIAction(title: "Try Sample Document") { _ in onTrySample() }
            mainStack.addArrangedSubview(UIButton(configuration: config, primaryAction: action))
        }
        mainStack.addArrangedSubview(recentScansCard)
        mainStack.axis = .vertical
        mainStack.alignment = .fill
        mainStack.spacing = 20
        mainStack.setCustomSpacing(4, after: logoContainer)
        mainStack.setCustomSpacing(28, after: scanButton)
        mainStack.translatesAutoresizingMaskIntoConstraints = false

        // Trust label — pinned to the bottom of the content
        let trustLabel = UILabel()
        trustLabel.text = "Your document data stays on your device and its backups unless you choose to share it."
        trustLabel.font = .preferredFont(forTextStyle: .footnote)
        trustLabel.textColor = .tertiaryLabel
        trustLabel.textAlignment = .center
        trustLabel.numberOfLines = 0
        trustLabel.translatesAutoresizingMaskIntoConstraints = false

        // Scroll view: lets content scroll instead of overlapping when it doesn't
        // fit the available height (e.g. landscape with several recent scans).
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        // Explicitly tell the nav bar which scroll view drives its large-title
        // collapse/expand tracking. Without this it falls back to an implicit
        // heuristic that can fail to pick up a scroll view like this one (pinned to
        // safeAreaLayoutGuide.topAnchor rather than extending under the bar),
        // leaving the large title stuck obscured after a landscape -> portrait
        // rotation until the user manually scrolls to the top.
        setContentScrollView(scrollView, for: .top)

        let contentView = UIView()
        contentView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentView)
        contentView.addSubview(mainStack)
        contentView.addSubview(trustLabel)

        // Main stack centering: a soft preference (not required) so that when content is
        // taller than the viewport — e.g. portrait with a capability warning + wrapped
        // title + recent scans — the required top/bottom constraints below win instead,
        // top-aligning the stack so the icon stays on-screen rather than being centered
        // past the scroll view's initial (0,0) offset.
        let centerConstraint = mainStack.centerYAnchor.constraint(equalTo: contentView.centerYAnchor, constant: -20)
        centerConstraint.priority = UILayoutPriority(250)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            contentView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            contentView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            contentView.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            contentView.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),
            contentView.heightAnchor.constraint(greaterThanOrEqualTo: scrollView.frameLayoutGuide.heightAnchor),

            // Trust label: bottom-anchored
            trustLabel.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
            trustLabel.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
            trustLabel.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -16),

            // Main stack: roughly centered, with safe margins and a gap above the trust label
            mainStack.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
            mainStack.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
            centerConstraint,
            mainStack.topAnchor.constraint(greaterThanOrEqualTo: contentView.topAnchor, constant: 24),
            mainStack.bottomAnchor.constraint(lessThanOrEqualTo: trustLabel.topAnchor, constant: -16)
        ])
    }

    private func buildRecentScansCard() {
        recentScansCard.backgroundColor = .secondarySystemBackground
        recentScansCard.layer.cornerRadius = 12
        recentScansCard.isHidden = true

        // Header row: "Recent Scans" + "See all" button
        let headerLabel = UILabel()
        headerLabel.text = "Recent Scans"
        headerLabel.font = .preferredFont(forTextStyle: .headline)

        let seeAllButton = UIButton(type: .system)
        seeAllButton.setTitle("See all", for: .normal)
        seeAllButton.titleLabel?.font = .preferredFont(forTextStyle: .subheadline)
        seeAllButton.setContentHuggingPriority(.required, for: .horizontal)
        seeAllButton.addTarget(self, action: #selector(historyTapped), for: .touchUpInside)

        let headerRow = UIStackView(arrangedSubviews: [headerLabel, UIView(), seeAllButton])
        headerRow.axis = .horizontal
        headerRow.alignment = .center

        // Row container — filled dynamically in refreshRecentScans
        recentScansRowStack.axis = .vertical
        recentScansRowStack.spacing = 0

        let cardContent = UIStackView(arrangedSubviews: [headerRow, recentScansRowStack])
        cardContent.axis = .vertical
        cardContent.spacing = 4
        cardContent.translatesAutoresizingMaskIntoConstraints = false

        recentScansCard.addSubview(cardContent)
        NSLayoutConstraint.activate([
            cardContent.topAnchor.constraint(equalTo: recentScansCard.topAnchor, constant: 14),
            cardContent.bottomAnchor.constraint(equalTo: recentScansCard.bottomAnchor, constant: -14),
            cardContent.leadingAnchor.constraint(equalTo: recentScansCard.leadingAnchor, constant: 16),
            cardContent.trailingAnchor.constraint(equalTo: recentScansCard.trailingAnchor, constant: -16)
        ])
    }

    // MARK: - Refresh

    private func refreshCapabilities() {
        var problems: [String] = []
        if !CapabilityChecker.cameraAvailable() { problems.append("Camera unavailable") }
        if !CapabilityChecker.nfcAvailable()    { problems.append("Chip scanning unavailable on this device") }
        scanButton.isEnabled = CapabilityChecker.cameraAvailable()
        capabilityLabel.text = problems.joined(separator: "\n")
        capabilityLabel.isHidden = problems.isEmpty
    }

    private func refreshRecentScans() {
        recentScansRowStack.arrangedSubviews.forEach { $0.removeFromSuperview() }

        let recent = Array(ScanHistoryStore.shared.all().prefix(3))
        recentScansCard.isHidden = recent.isEmpty

        for (index, item) in recent.enumerated() {
            if index > 0 {
                let sep = UIView()
                sep.backgroundColor = .separator
                sep.heightAnchor.constraint(equalToConstant: 0.5).isActive = true
                recentScansRowStack.addArrangedSubview(sep)
            }
            recentScansRowStack.addArrangedSubview(makeRecentRow(for: item))
        }
    }

    private func makeRecentRow(for item: ScanHistoryItem) -> UIView {
        let nameLabel = UILabel()
        nameLabel.text = item.displayName
        nameLabel.font = .preferredFont(forTextStyle: .subheadline)
        nameLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let dateLabel = UILabel()
        dateLabel.text = Self.rowDateFormatter.string(from: item.scannedAt)
        dateLabel.font = .preferredFont(forTextStyle: .caption1)
        dateLabel.textColor = .tertiaryLabel
        dateLabel.setContentHuggingPriority(.required, for: .horizontal)
        dateLabel.setContentCompressionResistancePriority(.required, for: .horizontal)

        let rowStack = UIStackView(arrangedSubviews: [nameLabel, dateLabel])
        rowStack.axis = .horizontal
        rowStack.alignment = .center
        rowStack.spacing = 8
        rowStack.isUserInteractionEnabled = false
        rowStack.translatesAutoresizingMaskIntoConstraints = false

        // UIButton wrapper so the whole row is tappable with a highlight effect
        let button = RecentScanButton(type: .system)
        button.historyItem = item
        button.addTarget(self, action: #selector(recentRowTapped(_:)), for: .touchUpInside)

        button.addSubview(rowStack)
        NSLayoutConstraint.activate([
            rowStack.topAnchor.constraint(equalTo: button.topAnchor, constant: 10),
            rowStack.bottomAnchor.constraint(equalTo: button.bottomAnchor, constant: -10),
            rowStack.leadingAnchor.constraint(equalTo: button.leadingAnchor),
            rowStack.trailingAnchor.constraint(equalTo: button.trailingAnchor)
        ])

        return button
    }

    // MARK: - Actions

    @objc private func go() { onStartPassportFlow?() }
    @objc private func historyTapped() { onShowHistory?() }
    @objc private func settingsTapped() { onShowSettings?() }

    @objc private func recentRowTapped(_ sender: RecentScanButton) {
        guard let item = sender.historyItem else { return }
        let chip = ChipData(cborData: item.cborData, summary: nil, aaChallenge: item.aaChallenge, isSample: item.isSample, isImported: item.isImported)
        let vc = PassportViewController.display(chipData: chip)
        vc.title = item.displayName
        navigationController?.pushViewController(vc, animated: true)
    }

    // MARK: - Formatters

    private static let rowDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "d MMM, HH:mm"
        return f
    }()
}

// MARK: - Private helpers

// Carries the history item through the button action without needing objc_setAssociatedObject
private final class RecentScanButton: UIButton {
    var historyItem: ScanHistoryItem?
}
