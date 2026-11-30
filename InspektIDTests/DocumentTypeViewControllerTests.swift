//
//  DocumentTypeViewControllerTests.swift
//  InspektIDTests
//

import Testing
import UIKit
@testable import InspektID

@MainActor
struct DocumentTypeViewControllerTests {

    /// The screen in a window, so its animations run as they do in the app.
    private func showScreen() -> (DocumentTypeViewController, UIWindow) {
        let vc = DocumentTypeViewController()
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = vc
        window.makeKeyAndVisible()
        vc.view.layoutIfNeeded()
        return (vc, window)
    }

    private func buttons(in view: UIView) -> [UIButton] {
        view.subviews.flatMap { sub -> [UIButton] in
            (sub as? UIButton).map { [$0] } ?? buttons(in: sub)
        }
    }

    @Test func hasACardForEachUnlockMethod() {
        let (vc, window) = showScreen()
        defer { window.isHidden = true }
        #expect(buttons(in: vc.view).count == 2)
    }

    @Test func pressingACardDimsItBriefly() async throws {
        let (vc, window) = showScreen()
        defer { window.isHidden = true }
        let card = try #require(buttons(in: vc.view).first)

        card.sendActions(for: .touchDown)
        #expect(abs(card.alpha - 0.6) < 0.001)

        // 0.1 s to dim, then 0.15 s back; extra margin for slow CI runners.
        try await Task.sleep(for: .seconds(1))
        #expect(card.alpha == 1)
    }

    @Test func tappingTheCardsChoosesTheUnlockMethod() throws {
        let (vc, window) = showScreen()
        defer { window.isHidden = true }
        var chosen: [String] = []
        vc.onScanMRZ = { chosen.append("mrz") }
        vc.onEnterCAN = { chosen.append("can") }

        let cards = buttons(in: vc.view)
        try #require(cards.count == 2)
        cards[0].sendActions(for: .touchUpInside)
        cards[1].sendActions(for: .touchUpInside)
        #expect(chosen == ["mrz", "can"])
    }
}
