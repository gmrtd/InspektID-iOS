//
//  CANEntryViewController.swift
//  InspektID
//

import UIKit

/// Allows the user to enter the 6-digit Card Access Number (CAN) printed on
/// the front of an identity card. The CAN is used for PACE authentication
/// instead of the MRZ when the user cannot or does not want to scan the data strip.
final class CANEntryViewController: UIViewController {

    var onCANEntered: ((String) -> Void)?

    private let digitBoxes = (0..<6).map { _ in CANDigitBox() }
    private let continueButton = UIButton(type: .system)
    private let hiddenField = UITextField()

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Enter CAN"
        view.backgroundColor = .systemBackground
        buildLayout()
        buildHiddenTextField()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        hiddenField.becomeFirstResponder()
    }

    // MARK: - Layout

    private func buildLayout() {
        // Icon
        let iconConfig = UIImage.SymbolConfiguration(pointSize: 48, weight: .thin)
        let iconView = UIImageView(image: UIImage(systemName: "creditcard.viewfinder",
                                                  withConfiguration: iconConfig))
        iconView.tintColor = .tintColor
        iconView.contentMode = .scaleAspectFit

        // Heading
        let heading = UILabel()
        heading.text = "Card Access Number"
        heading.font = UIFont.preferredFont(forTextStyle: .title3).withTraits(.traitBold)
        heading.textAlignment = .center
        heading.adjustsFontForContentSizeCategory = true

        // Body
        let body = UILabel()
        body.text = "Enter the 6-digit CAN printed in the\nbottom-right corner of your identity card."
        body.font = .preferredFont(forTextStyle: .subheadline)
        body.textColor = .secondaryLabel
        body.textAlignment = .center
        body.numberOfLines = 0
        body.adjustsFontForContentSizeCategory = true

        // Digit boxes row
        let boxRow = UIStackView(arrangedSubviews: digitBoxes)
        boxRow.axis = .horizontal
        boxRow.spacing = 10
        boxRow.distribution = .fillEqually

        // Make each box tappable to bring up keyboard
        digitBoxes.forEach { box in
            let tap = UITapGestureRecognizer(target: self, action: #selector(boxTapped))
            box.addGestureRecognizer(tap)
        }

        // Continue button
        var btnConfig = UIButton.Configuration.filled()
        btnConfig.title = "Continue"
        btnConfig.cornerStyle = .large
        btnConfig.buttonSize = .large
        continueButton.configuration = btnConfig
        continueButton.isEnabled = false
        continueButton.addTarget(self, action: #selector(continueTapped), for: .touchUpInside)

        // Help note
        let helpLabel = UILabel()
        helpLabel.text = "Where is the CAN? Look for a 6-digit number in the bottom-right of the card front, above the MRZ."
        helpLabel.font = .preferredFont(forTextStyle: .footnote)
        helpLabel.textColor = .tertiaryLabel
        helpLabel.textAlignment = .center
        helpLabel.numberOfLines = 0

        // Main stack
        let stack = UIStackView(arrangedSubviews: [
            iconView, heading, body, boxRow, continueButton, helpLabel
        ])
        stack.axis = .vertical
        stack.alignment = .fill
        stack.spacing = 16
        stack.setCustomSpacing(4, after: iconView)
        stack.setCustomSpacing(24, after: body)
        stack.setCustomSpacing(24, after: boxRow)
        stack.setCustomSpacing(20, after: continueButton)
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
            stack.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -40),
            stack.topAnchor.constraint(greaterThanOrEqualTo: view.safeAreaLayoutGuide.topAnchor, constant: 24),
        ])
    }

    private func buildHiddenTextField() {
        hiddenField.keyboardType = .numberPad
        hiddenField.delegate = self
        hiddenField.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(hiddenField)
        NSLayoutConstraint.activate([
            hiddenField.widthAnchor.constraint(equalToConstant: 0),
            hiddenField.heightAnchor.constraint(equalToConstant: 0),
            hiddenField.topAnchor.constraint(equalTo: view.topAnchor),
            hiddenField.leadingAnchor.constraint(equalTo: view.leadingAnchor),
        ])
        hiddenField.addTarget(self, action: #selector(textChanged), for: .editingChanged)
        hiddenField.isAccessibilityElement = false
    }

    // MARK: - Input handling

    @objc private func boxTapped() {
        hiddenField.becomeFirstResponder()
    }

    @objc private func textChanged() {
        // Clamp to 6 digits, digits only
        let digits = (hiddenField.text ?? "")
            .filter(\.isNumber)
            .prefix(6)
        let clamped = String(digits)

        // Prevent the text field from holding more than 6 chars
        if hiddenField.text != clamped {
            hiddenField.text = clamped
        }

        updateBoxes(with: clamped)
        continueButton.isEnabled = clamped.count == 6
    }

    private func updateBoxes(with digits: String) {
        for (i, box) in digitBoxes.enumerated() {
            if i < digits.count {
                let index = digits.index(digits.startIndex, offsetBy: i)
                box.set(digit: String(digits[index]), isActive: i == digits.count - 1)
            } else {
                box.set(digit: nil, isActive: i == digits.count)
            }
        }
    }

    @objc private func continueTapped() {
        let can = hiddenField.text ?? ""
        guard can.count == 6 else { return }
        hiddenField.resignFirstResponder()
        onCANEntered?(can)
    }
}

// MARK: - UITextFieldDelegate

extension CANEntryViewController: UITextFieldDelegate {
    func textField(_ textField: UITextField,
                   shouldChangeCharactersIn range: NSRange,
                   replacementString string: String) -> Bool {
        // Block non-numeric input (paste, etc.)
        let allowed = CharacterSet.decimalDigits
        guard string.unicodeScalars.allSatisfy({ allowed.contains($0) }) || string.isEmpty else {
            return false
        }
        let current = textField.text ?? ""
        let projected = (current as NSString).replacingCharacters(in: range, with: string)
        return projected.count <= 6
    }
}

// MARK: - CANDigitBox

/// A single digit cell in the CAN entry row.
private final class CANDigitBox: UIView {

    private let label = UILabel()
    private let cursor = UIView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .secondarySystemBackground
        layer.cornerRadius = 10
        layer.borderWidth = 1.5
        layer.borderColor = UIColor.separator.cgColor

        label.font = .monospacedDigitSystemFont(ofSize: 26, weight: .semibold)
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)

        cursor.backgroundColor = .tintColor
        cursor.layer.cornerRadius = 1
        cursor.translatesAutoresizingMaskIntoConstraints = false
        cursor.isHidden = true
        addSubview(cursor)

        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: centerXAnchor),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),

            cursor.centerXAnchor.constraint(equalTo: centerXAnchor),
            cursor.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),
            cursor.widthAnchor.constraint(equalToConstant: 2),
            cursor.heightAnchor.constraint(equalToConstant: 18),

            heightAnchor.constraint(equalTo: widthAnchor, multiplier: 1.3),
        ])

        startBlinking()
    }

    required init?(coder: NSCoder) { fatalError() }

    func set(digit: String?, isActive: Bool) {
        label.text = digit
        if isActive {
            layer.borderColor = UIColor.tintColor.cgColor
            cursor.isHidden = false
        } else {
            layer.borderColor = digit != nil
                ? UIColor.tintColor.withAlphaComponent(0.4).cgColor
                : UIColor.separator.cgColor
            cursor.isHidden = true
        }
    }

    private func startBlinking() {
        let anim = CABasicAnimation(keyPath: "opacity")
        anim.fromValue = 1
        anim.toValue = 0
        anim.duration = 0.5
        anim.autoreverses = true
        anim.repeatCount = .infinity
        cursor.layer.add(anim, forKey: "blink")
    }
}

// MARK: - UIFont helper

private extension UIFont {
    func withTraits(_ traits: UIFontDescriptor.SymbolicTraits) -> UIFont {
        guard let descriptor = fontDescriptor.withSymbolicTraits(traits) else { return self }
        return UIFont(descriptor: descriptor, size: 0)
    }
}
