//
//  ChatMessageCollectionView.swift
//  Bloom
//

import SwiftUI

/// Everything the feed needs from SwiftUI in one value, so the bridge has a single update call.
struct ChatFeedUpdate {
    let rows: [MessageRow]
    let appearing: Set<UUID>
    let seenID: Int
    let hasMore: Bool
    let isLoadingOlder: Bool
    let lifted: UUID?
    let accent: AppAccent
    let topInset: CGFloat
    let composerHeight: CGFloat
}

/// SwiftUI bridge for the UIKit message feed. Only the feed is UIKit; the composer and overlays stay.
struct ChatMessageCollectionView: UIViewControllerRepresentable {
    let store: MessagesStore
    let accent: AppAccent
    let topInset: CGFloat
    let composerHeight: CGFloat

    @Environment(KeyboardTracker.self) private var keyboard
    @Environment(ChatContextMenuModel.self) private var contextMenu

    func makeUIViewController(context: Context) -> ChatMessageCollectionController {
        let controller = ChatMessageCollectionController()
        controller.keyboard = keyboard
        controller.contextMenu = contextMenu
        controller.onLoadOlder = { [weak store] in
            guard let store else { return }
            Task { await store.loadOlder() }
        }
        controller.onDidShow = { [weak store] id in
            store?.didShowMessage(id)
        }
        controller.onDelete = { [weak store] item in
            store?.removeItems { $0.id == item.id }
        }
        return controller
    }

    func updateUIViewController(_ controller: ChatMessageCollectionController, context: Context) {
        controller.keyboard = keyboard
        controller.contextMenu = contextMenu
        controller.update(ChatFeedUpdate(
            rows: store.rows,
            appearing: store.appearingMessageIDs,
            seenID: store.lastSeenId,
            hasMore: store.hasMore,
            isLoadingOlder: store.isLoadingOlder,
            lifted: contextMenu.liftedRenderID,
            accent: accent,
            topInset: topInset,
            composerHeight: composerHeight
        ))
    }
}
