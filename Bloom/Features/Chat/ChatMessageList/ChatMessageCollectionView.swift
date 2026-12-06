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
    var hiddenMessages: Set<Int> = []
    var returnSources: [Int: CGRect] = [:]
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
    let scroll: ChatScrollModel

    @Environment(KeyboardTracker.self) private var keyboard
    @Environment(ChatContextMenuModel.self) private var contextMenu
    @Environment(ChatThreadModel.self) private var thread

    func makeUIViewController(context: Context) -> ChatMessageCollectionController {
        let controller = ChatMessageCollectionController()
        attach(controller)
        controller.onLoadOlder = { [weak store] in
            guard let store else { return }
            Task { await store.loadOlder() }
        }
        controller.onDidShow = { [weak store] id in store?.didShowMessage(id) }
        controller.onDelete = { [weak store] item in
            store?.removeItems { $0.id == item.id }
        }
        controller.onReply = { [weak store, weak thread, weak controller] item in
            guard let store else { return }
            store.beginReply(item)
            guard thread?.parentID == nil else { return }
            // Replying to a reply joins its root thread instead of opening a new one.
            let rootID = store.threadRoot(for: item.id)
            let parentID = store.data.contains(where: { $0.id == rootID }) ? rootID : item.id
            store.threadRootID = parentID
            thread?.open(parentID, sources: Self.sources(of: parentID, store: store, controller: controller))
            Task {
                await store.loadThread(item.id)
                let resolved = store.threadRoot(for: item.id)
                if thread?.parentID != nil, resolved != parentID {
                    store.threadRootID = resolved
                    thread?.retarget(to: resolved)
                }
            }
        }
        controller.onOpenThread = { [weak store, weak thread, weak controller] id in
            guard let store else { return }
            let rootID = store.threadRoot(for: id)
            let parentID = store.data.contains(where: { $0.id == rootID }) ? rootID : id
            store.threadRootID = parentID
            thread?.open(parentID, sources: Self.sources(of: parentID, store: store, controller: controller))
            Task {
                await store.loadThread(id)
                let resolved = store.threadRoot(for: id)
                if thread?.parentID != nil, resolved != parentID {
                    store.threadRootID = resolved
                    thread?.retarget(to: resolved)
                }
            }
        }
        return controller
    }

    private func attach(_ controller: ChatMessageCollectionController) {
        scroll.controller = controller
        controller.onScrollDistance = { [weak scroll] distance in
            scroll?.update(distance: distance)
        }
        controller.keyboard = keyboard
        controller.contextMenu = contextMenu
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
            hiddenMessages: Set(thread.sources.keys),
            returnSources: thread.returnSources,
            accent: accent,
            topInset: topInset,
            composerHeight: composerHeight
        ))
    }

    /// Frames of the rows the thread will show; only those leave the feed, the rest stay visible.
    private static func sources(
        of parentID: Int,
        store: MessagesStore?,
        controller: ChatMessageCollectionController?
    ) -> [Int: CGRect] {
        guard let store else { return [:] }
        let ids = Set([parentID] + store.data.filter { $0.threadID == parentID }.map(\.id))
        return (controller?.visibleBubbleFrames ?? [:]).filter { ids.contains($0.key) }
    }
}
