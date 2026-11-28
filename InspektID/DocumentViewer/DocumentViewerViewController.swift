//
//  DocumentViewerViewController.swift
//  InspektID
//

import GmrtdKit
import UIKit

// MARK: - DocumentViewerViewController

final class DocumentViewerViewController: UIViewController {
    private let segmented = UISegmentedControl(items: ["Summary", "Technical"])
    private var summaryVC: PassportViewController?
    private var technicalVC: PassportViewController?
    private var activeChild: PassportViewController?
    private let chipData: ChipData
    private let contentContainer = UIView()
    private let loadingIndicator = UIActivityIndicatorView(style: .large)
    private var exportIssuingCountry: String?
    private var exportDocumentNumber: String?

    init(chipData: ChipData) {
        self.chipData = chipData
        super.init(nibName: nil, bundle: nil)
        title = "Document"
    }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground

        navigationItem.largeTitleDisplayMode = .never

        if chipData.cborData != nil {
            navigationItem.rightBarButtonItem = UIBarButtonItem(
                image: UIImage(systemName: "square.and.arrow.up"),
                style: .plain,
                target: self,
                action: #selector(shareTapped)
            )
        }

        contentContainer.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(contentContainer)

        var contentTopAnchor = view.safeAreaLayoutGuide.topAnchor
        if chipData.isSample {
            let banner = makeSampleBanner()
            view.addSubview(banner)
            NSLayoutConstraint.activate([
                banner.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
                banner.leadingAnchor.constraint(equalTo: view.leadingAnchor),
                banner.trailingAnchor.constraint(equalTo: view.trailingAnchor)
            ])
            contentTopAnchor = banner.bottomAnchor
        } else if chipData.isImported {
            let banner = makeImportedBanner()
            view.addSubview(banner)
            NSLayoutConstraint.activate([
                banner.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
                banner.leadingAnchor.constraint(equalTo: view.leadingAnchor),
                banner.trailingAnchor.constraint(equalTo: view.trailingAnchor)
            ])
            contentTopAnchor = banner.bottomAnchor
        }

        NSLayoutConstraint.activate([
            contentContainer.topAnchor.constraint(equalTo: contentTopAnchor),
            contentContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            contentContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            contentContainer.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        loadingIndicator.hidesWhenStopped = true
        loadingIndicator.translatesAutoresizingMaskIntoConstraints = false
        contentContainer.addSubview(loadingIndicator)
        NSLayoutConstraint.activate([
            loadingIndicator.centerXAnchor.constraint(equalTo: contentContainer.centerXAnchor),
            loadingIndicator.centerYAnchor.constraint(equalTo: contentContainer.centerYAnchor)
        ])
        loadingIndicator.startAnimating()

        // Regenerate the document's JSON live from its saved CBOR on every viewer
        // open, rather than rendering from a value captured once at read time.
        // Only this app's own scans are a trusted source (their Chip Authentication /
        // PACE-CAM evidence counts as at read time); imported files and the bundled
        // sample came from elsewhere, so they're re-verified as untrusted.
        let cborData = chipData.cborData
        let aaChallenge = chipData.aaChallenge
        let trustedSource = !chipData.isImported && !chipData.isSample
        DispatchQueue.global().async { [weak self] in
            let result = DocumentJsonRegenerator.regenerate(fromCbor: cborData, aaChallenge: aaChallenge, trustedSource: trustedSource)
            DispatchQueue.main.async {
                self?.handleRegeneration(result)
            }
        }
    }

    private func handleRegeneration(_ result: Result<RegeneratedDocument, DocumentJsonRegenerationError>) {
        loadingIndicator.stopAnimating()

        switch result {
        case let .success(regenerated):
            guard let technicalData = regenerated.technicalJson.data(using: .utf8),
                  let technicalRoot = try? JSON.parse(technicalData) else {
                showErrorState(message: "This document's data could not be parsed.")
                return
            }

            let attrs = regenerated.summary.identityAttributes
            exportIssuingCountry = attrs?.issuingState?.alpha3 ?? attrs?.issuingState?.name
            exportDocumentNumber = attrs?.documentNumber

            segmented.selectedSegmentIndex = 0
            segmented.addTarget(self, action: #selector(segmentChanged), for: .valueChanged)
            segmented.setWidth(110, forSegmentAt: 0)
            segmented.setWidth(110, forSegmentAt: 1)
            navigationItem.titleView = segmented

            // An untrusted re-verification (imported file / sample) never counts replayed chip
            // authentication, so name the method that *was* performed rather than implying
            // the document has no clone protection.
            let trustedSource = !chipData.isImported && !chipData.isSample
            let unconfirmedChipAuth = trustedSource ? nil : Icao9303Sections.performedChipAuthMethod(technicalRoot)
            let summary = PassportViewController(sections: Icao9303Sections.summaryFromDocumentSummary(
                regenerated.summary,
                failedChipAuth: Icao9303Sections.failedChipAuthMethod(technicalRoot),
                unconfirmedChipAuth: unconfirmedChipAuth))
            let technical = PassportViewController(sections: Icao9303Sections.technicalFromJson(technicalRoot, summary: regenerated.summary))
            summaryVC = summary
            technicalVC = technical
            activate(summary)

        case let .failure(error):
            showErrorState(message: errorMessage(for: error))
        }
    }

    private func errorMessage(for error: DocumentJsonRegenerationError) -> String {
        switch error {
        case .missingCbor:
            return "This scan doesn't have a saved verifiable document to display. This can happen with scans saved before this feature was added."
        case .verifierUnavailable:
            return "This document's saved data could not be verified or displayed."
        case let .verificationFailed(underlying):
            return "This document's saved data could not be verified or displayed. \(underlying.localizedDescription)"
        case .invalidUtf8:
            return "This document's saved data could not be displayed due to an unexpected error."
        case .summaryDecodingFailed:
            return "This document's saved data could not be displayed due to an unexpected error."
        }
    }

    private func showErrorState(message: String) {
        let stateView = makeErrorState(message: message)
        stateView.translatesAutoresizingMaskIntoConstraints = false
        contentContainer.addSubview(stateView)
        NSLayoutConstraint.activate([
            stateView.centerXAnchor.constraint(equalTo: contentContainer.centerXAnchor),
            stateView.centerYAnchor.constraint(equalTo: contentContainer.centerYAnchor),
            stateView.leadingAnchor.constraint(greaterThanOrEqualTo: contentContainer.leadingAnchor, constant: 32),
            stateView.trailingAnchor.constraint(lessThanOrEqualTo: contentContainer.trailingAnchor, constant: -32)
        ])
    }

    private func makeErrorState(message: String) -> UIView {
        let icon = UIImageView(image: UIImage(systemName: "exclamationmark.triangle"))
        icon.tintColor = .tertiaryLabel
        icon.contentMode = .scaleAspectFit
        icon.translatesAutoresizingMaskIntoConstraints = false
        icon.widthAnchor.constraint(equalToConstant: 48).isActive = true
        icon.heightAnchor.constraint(equalToConstant: 48).isActive = true

        let title = UILabel()
        title.text = "Unable to Display Document"
        title.font = .preferredFont(forTextStyle: .headline)
        title.textColor = .secondaryLabel
        title.textAlignment = .center

        let subtitle = UILabel()
        subtitle.text = message
        subtitle.font = .preferredFont(forTextStyle: .subheadline)
        subtitle.textColor = .tertiaryLabel
        subtitle.textAlignment = .center
        subtitle.numberOfLines = 0

        let stack = UIStackView(arrangedSubviews: [icon, title, subtitle])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 8
        return stack
    }

    private func makeSampleBanner() -> UIView {
        let banner = UIView()
        banner.translatesAutoresizingMaskIntoConstraints = false
        banner.backgroundColor = .systemOrange

        let icon = UIImageView(image: UIImage(systemName: "exclamationmark.triangle.fill"))
        icon.tintColor = .white
        icon.setContentHuggingPriority(.required, for: .horizontal)

        let label = UILabel()
        label.text = "Sample Document — Not a Real Identity"
        label.textColor = .white
        label.font = .preferredFont(forTextStyle: .footnote)
        label.adjustsFontForContentSizeCategory = true
        label.numberOfLines = 0

        let stack = UIStackView(arrangedSubviews: [icon, label])
        stack.axis = .horizontal
        stack.alignment = .center
        stack.spacing = 6
        stack.translatesAutoresizingMaskIntoConstraints = false
        banner.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: banner.topAnchor, constant: 6),
            stack.bottomAnchor.constraint(equalTo: banner.bottomAnchor, constant: -6),
            stack.leadingAnchor.constraint(equalTo: banner.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: banner.trailingAnchor, constant: -16)
        ])

        return banner
    }

    private func makeImportedBanner() -> UIView {
        let banner = UIView()
        banner.translatesAutoresizingMaskIntoConstraints = false
        banner.backgroundColor = .secondarySystemBackground

        let icon = UIImageView(image: UIImage(systemName: "square.and.arrow.down"))
        icon.tintColor = .secondaryLabel
        icon.setContentHuggingPriority(.required, for: .horizontal)

        let label = UILabel()
        label.text = "Imported Document — Added to Scan History"
        label.textColor = .secondaryLabel
        label.font = .preferredFont(forTextStyle: .footnote)
        label.adjustsFontForContentSizeCategory = true
        label.numberOfLines = 0

        let stack = UIStackView(arrangedSubviews: [icon, label])
        stack.axis = .horizontal
        stack.alignment = .center
        stack.spacing = 6
        stack.translatesAutoresizingMaskIntoConstraints = false
        banner.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: banner.topAnchor, constant: 6),
            stack.bottomAnchor.constraint(equalTo: banner.bottomAnchor, constant: -6),
            stack.leadingAnchor.constraint(equalTo: banner.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: banner.trailingAnchor, constant: -16)
        ])

        return banner
    }

    @objc private func segmentChanged() {
        guard let summary = summaryVC, let technical = technicalVC else { return }
        activate(segmented.selectedSegmentIndex == 0 ? summary : technical)
    }

    private func activate(_ child: PassportViewController) {
        guard child !== activeChild else { return }
        activeChild?.view.isHidden = true
        if child.parent == nil {
            addChild(child)
            child.view.frame = contentContainer.bounds
            child.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            contentContainer.addSubview(child.view)
            child.didMove(toParent: self)
        } else {
            child.view.isHidden = false
        }
        activeChild = child
    }

    @objc private func shareTapped() {
        guard let cbor = chipData.cborData,
              let tempURL = try? TemporaryFiles.writeExport(cbor, filename: exportFilename()) else { return }
        let activity = UIActivityViewController(activityItems: [tempURL], applicationActivities: nil)
        activity.completionWithItemsHandler = { _, _, _, _ in TemporaryFiles.removeExport(tempURL) }
        activity.popoverPresentationController?.barButtonItem = navigationItem.rightBarButtonItem
        present(activity, animated: true)
    }

    private func exportFilename() -> String {
        Self.exportFilename(issuingCountry: exportIssuingCountry, documentNumber: exportDocumentNumber)
    }

    /// `COUNTRY-DOCNUMBER.gmrtd`. Both values come from the chip, or from an imported file,
    /// so anything other than letters and digits becomes "-", and each part is capped so
    /// the name stays well within the file system's 255-byte limit.
    static func exportFilename(issuingCountry: String?, documentNumber: String?) -> String {
        guard let country = issuingCountry, !country.isEmpty,
              let docNumber = documentNumber, !docNumber.isEmpty else {
            return "document.gmrtd"
        }
        return "\(sanitizeForFilename(country))-\(sanitizeForFilename(docNumber)).gmrtd"
    }

    // 2 × 30 scalars × up to 4 UTF-8 bytes, plus "-" and ".gmrtd", stays under 255 bytes.
    private static let maxFilenamePartLength = 30

    private static func sanitizeForFilename(_ s: String) -> String {
        let allowed = CharacterSet.alphanumerics
        let scalars = s.unicodeScalars.prefix(maxFilenamePartLength)
        return String(scalars.map { allowed.contains($0) ? Character($0) : "-" })
    }
}
