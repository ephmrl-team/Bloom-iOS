//
//  ChatScrollModel.swift
//  Bloom
//

import Foundation

/// The feed reports how far it is from the newest message; only a threshold crossing flips
/// `isScrolledUp`, so the composer does not re-render on every scroll frame.
@Observable
@MainActor
final class ChatScrollModel {
    /// The button appears once the user is a whole button height away from the newest message.
    static let threshold: CGFloat = 44

    private(set) var isScrolledUp = false
    weak var controller: ChatMessageCollectionController?
    @ObservationIgnored private weak var mainController: ChatMessageCollectionController?
    @ObservationIgnored private var mainScrolledUp = false

    func attachMain(_ controller: ChatMessageCollectionController) {
        mainController = controller
        self.controller = controller
    }

    func bindThread(_ controller: ChatMessageCollectionController) {
        if self.controller === mainController {
            mainScrolledUp = isScrolledUp
        }
        self.controller = controller
        isScrolledUp = false
    }

    func restoreMain() {
        guard let mainController else { return }
        controller = mainController
        isScrolledUp = mainScrolledUp
    }

    func update(distance: CGFloat, from source: ChatMessageCollectionController) {
        guard controller === source else { return }
        let scrolledUp = distance > Self.threshold
        guard scrolledUp != isScrolledUp else { return }
        isScrolledUp = scrolledUp
    }

    func scrollToBottom() {
        isScrolledUp = false
        controller?.scrollToBottom()
    }
}
