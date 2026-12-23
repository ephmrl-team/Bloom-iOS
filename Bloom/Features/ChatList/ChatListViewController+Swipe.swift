//
//  ChatListViewController+Swipe.swift
//  Bloom
//

import BloomCore
import SwiftUI
import UIKit

extension ChatListViewController {
    func swipeActions(for model: ChatListRowModel) -> [UIContextualAction] {
        [pinSwipeAction(for: model), muteSwipeAction(for: model)]
    }

    private func pinSwipeAction(for model: ChatListRowModel) -> UIContextualAction {
        let manager = bloomManager
        let chatID = model.chatID
        let accent = snapshot?.accent ?? .blue
        let color = accent == .black && traitCollection.userInterfaceStyle == .dark
            ? UIColor(Theme.colors.switcher)
            : UIColor(accent.color)
        return swipeAction(
            title: pinTitle(for: model),
            image: model.chat.isPinned ? "star.slashed" : "star",
            color: color
        ) {
            let isPinned = !model.chat.isPinned
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                Task { await manager.setChatPinned(chatID: chatID, isPinned: isPinned) }
            }
        }
    }

    private func muteSwipeAction(for model: ChatListRowModel) -> UIContextualAction {
        let manager = bloomManager
        let chatID = model.chatID
        return swipeAction(
            title: muteTitle(for: model),
            image: model.chat.isMuted ? "bell.slashed" : "bell",
            color: UIColor(Theme.colors.switcher)
        ) {
            let isMuted = !model.chat.isMuted
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                Task { await manager.setChatMuted(chatID: chatID, isMuted: isMuted) }
            }
        }
    }

    func deleteAction(for model: ChatListRowModel) -> UIContextualAction {
        swipeAction(
            title: String(localized: "Delete chat"),
            image: "trash",
            color: UIColor(Theme.colors.red)
        ) { [weak self] in
            guard let self else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                self.confirmDeleteChat(model)
            }
        }
    }

    func pinTitle(for model: ChatListRowModel) -> String {
        model.chat.isPinned ? String(localized: "Unpin") : String(localized: "Pin")
    }

    func muteTitle(for model: ChatListRowModel) -> String {
        model.chat.isMuted ? String(localized: "Unmute") : String(localized: "Mute")
    }

    func icon(_ name: String) -> UIImage? {
        UIImage(named: name)?.withRenderingMode(.alwaysTemplate)
    }

    private func swipeAction(
        title: String,
        image: String?,
        color: UIColor,
        handler: @escaping () -> Void
    ) -> UIContextualAction {
        let action = UIContextualAction(style: .normal, title: title) { _, _, done in
            handler()
            done(true)
        }
        action.image = image.flatMap(icon)
        action.backgroundColor = color
        return action
    }
}
