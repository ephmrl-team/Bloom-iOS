//
//  ChatMessageCollectionController+Menu.swift
//  Bloom
//

import BloomCore
import UIKit

extension ChatMessageCollectionController {
    func presentMenu(item: MessageItem, anchor: CGRect) {
        guard anchor.width > 0, anchor.height > 0 else { return }
        cancelReplySwipe()
        flight.cancel()
        // The menu bubble must wrap exactly like the row, so its size comes from the same metrics.
        let metrics = ChatBubbleLayout.metrics(for: item, width: collectionView.bounds.width)
        let rect = CGRect(origin: anchor.origin, size: metrics.size)
        let frame = collectionView.convert(collectionView.bounds, to: nil)
        keyboard?.suspendForContextMenu(viewportBottom: frame.maxY - collectionView.contentInset.top)
        let actions = menuActions(for: item)
        contextMenu?.previewImageLoader = loadPreviewImage
        contextMenu?.present(item: item, anchor: rect, actions: actions)
        contextMenu?.anchorProvider = { [weak self] item in self?.visibleBubbleFrames[item.id] }
    }

    private func menuActions(for item: MessageItem) -> ChatMenuActions {
        var actions = ChatMenuActions()
        actions.copy = {
            UIPasteboard.general.setItems([[UIPasteboard.typeAutomatic: item.content]], options: [.localOnly: true])
        }
        if unsentIDs.contains(item.id) {
            actions.resend = { [weak self] in self?.onResendUnsent?(item) }
            actions.delete = { [weak self] in self?.onDeleteUnsent?(item) }
        } else {
            if let onReply {
                actions.reply = { onReply(item) }
            }
            if let onForward {
                actions.forward = { onForward(item) }
            }
            addDeleteActions(to: &actions, item: item)
        }
        return actions
    }

    private func addDeleteActions(to actions: inout ChatMenuActions, item: MessageItem) {
        guard item.id > 0, let onDeleteMessage else { return }
        if item.me {
            actions.deleteForEveryone = { onDeleteMessage(item, true) }
        }
        actions.deleteForMe = { onDeleteMessage(item, false) }
    }
}
