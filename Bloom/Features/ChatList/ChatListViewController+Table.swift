//
//  ChatListViewController+Table.swift
//  Bloom
//

import BloomCore
import SwiftUI
import UIKit

extension ChatListViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        rows.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(
            withIdentifier: ChatListCell.reuseID,
            for: indexPath
        )
        guard let chatCell = cell as? ChatListCell, let model = row(at: indexPath) else {
            return cell
        }
        let snapshot = snapshot
        chatCell.configure(
            model: model,
            accent: snapshot?.accent ?? .blue,
            reduceMotion: snapshot?.reduceMotion ?? false
        )
        return chatCell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard let model = row(at: indexPath) else { return }
        router.push(.chat(id: model.chatID))
    }

    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        view.window?.endEditing(true)
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        if isAnimatingMove {
            pinnedBackgroundView.layer.removeAllAnimations()
        }
        updateOverlay()
    }

    func tableView(
        _ tableView: UITableView,
        contextMenuConfigurationForRowAt indexPath: IndexPath,
        point: CGPoint
    ) -> UIContextMenuConfiguration? {
        guard let model = row(at: indexPath) else { return nil }
        isContextMenuPresented = true
        return UIContextMenuConfiguration(
            identifier: nil,
            previewProvider: { [weak self] in self?.previewController(for: model) },
            actionProvider: { [weak self] _ in
                guard let self else { return nil }
                return UIMenu(title: "", children: self.menuActions(for: model))
            }
        )
    }

    func tableView(
        _ tableView: UITableView,
        willEndContextMenuInteraction configuration: UIContextMenuConfiguration,
        animator: (any UIContextMenuInteractionAnimating)?
    ) {
        isContextMenuDismissing = true
        let finish: () -> Void = { [weak self] in
            guard let self else { return }
            self.isContextMenuDismissing = false
            self.isContextMenuPresented = false
            let action = self.pendingContextMenuAction
            self.pendingContextMenuAction = nil
            action?()
        }
        if let animator {
            animator.addCompletion(finish)
        } else {
            finish()
        }
    }

    func tableView(
        _ tableView: UITableView,
        leadingSwipeActionsConfigurationForRowAt indexPath: IndexPath
    ) -> UISwipeActionsConfiguration? {
        guard let model = row(at: indexPath) else { return nil }
        let configuration = UISwipeActionsConfiguration(actions: swipeActions(for: model))
        configuration.performsFirstActionWithFullSwipe = true
        return configuration
    }

    func tableView(
        _ tableView: UITableView,
        trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath
    ) -> UISwipeActionsConfiguration? {
        guard let model = row(at: indexPath) else { return nil }
        let delete = deleteAction(for: model)
        let configuration = UISwipeActionsConfiguration(actions: [delete])
        configuration.performsFirstActionWithFullSwipe = false
        return configuration
    }

    func row(at indexPath: IndexPath) -> ChatListRowModel? {
        guard rows.indices.contains(indexPath.row) else { return nil }
        return rows[indexPath.row]
    }

    private func previewController(for model: ChatListRowModel) -> UIViewController {
        let store: MessagesStore
        if let active = bloomManager.activeMessagesStore, active.chatID == model.chatID {
            store = active
        } else {
            store = bloomManager.makeMessagesStore(chatID: model.chatID)
        }
        let width = snapshot?.previewWidth ?? 320
        let controller = ChatPreviewViewController(
            chat: model.chat,
            store: store,
            width: width,
            accent: snapshot?.accent ?? .blue,
            clearGlass: UserDefaults.standard.bool(forKey: ClearGlassSetting.storageKey),
            bloomManager: bloomManager,
            isTyping: model.isTyping,
            isRecording: model.isRecording
        )
        controller.preferredContentSize = CGSize(width: width, height: 480)
        controller.view.backgroundColor = UIColor(Theme.colors.background)
        return controller
    }

    private func menuActions(for model: ChatListRowModel) -> [UIAction] {
        let pin = UIAction(
            title: pinTitle(for: model),
            image: icon(model.chat.isPinned ? "star.slashed" : "star")
        ) { [weak self] _ in
            guard let self else { return }
            let chatID = model.chatID
            let isPinned = !model.chat.isPinned
            self.performAfterContextMenuDismissal {
                Task { await self.bloomManager.setChatPinned(chatID: chatID, isPinned: isPinned) }
            }
        }
        let mute = UIAction(
            title: muteTitle(for: model),
            image: icon(model.chat.isMuted ? "bell.slashed" : "bell")
        ) { [weak self] _ in
            guard let self else { return }
            let chatID = model.chatID
            let isMuted = !model.chat.isMuted
            self.performAfterContextMenuDismissal {
                Task { await self.bloomManager.setChatMuted(chatID: chatID, isMuted: isMuted) }
            }
        }
        return [pin, mute, deleteMenuAction(for: model)]
    }

    private func performAfterContextMenuDismissal(_ action: @escaping () -> Void) {
        if isContextMenuDismissing || isContextMenuPresented {
            pendingContextMenuAction = action
        } else {
            action()
        }
    }

    private func deleteMenuAction(for model: ChatListRowModel) -> UIAction {
        UIAction(
            title: String(localized: "Delete chat"),
            image: icon("trash"),
            attributes: .destructive
        ) { [weak self] _ in
            guard let self else { return }
            self.performAfterContextMenuDismissal {
                self.confirmDeleteChat(model)
            }
        }
    }
}
