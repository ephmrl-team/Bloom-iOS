//
//  ChatMessageCollectionView.swift
//  Bloom
//

import BloomCore
import SwiftUI
import UIKit

/// Everything the feed needs from SwiftUI in one value, so the bridge has a single update call.
struct ChatFeedUpdate {
    struct RowChange {
        let revision: Int
        let updates: [MessageRow.Update]?
        let removed: [MessageRow.RowID]
        let structureChanged: Bool
        let typingMorph: Bool
    }

    let rows: [MessageRow]
    let appearing: Set<UUID>
    let seenID: Int
    let hasMore: Bool
    let isLoadingOlder: Bool
    let lifted: UUID?
    var hiddenMessages: Set<Int> = []
    var returnSources: [Int: CGRect] = [:]
    var unsentIDs: Set<Int> = []
    var uploadProgress: [String: Double] = [:]
    var peerIsRecording = false
    let accent: AppAccent
    let clearGlass: Bool
    let topInset: CGFloat
    let composerHeight: CGFloat
    let rowChange: RowChange
}

/// SwiftUI bridge for the UIKit message feed. Only the feed is UIKit; the composer and overlays stay.
struct ChatMessageCollectionView: UIViewControllerRepresentable {
    let store: MessagesStore
    let accent: AppAccent
    let clearGlass: Bool
    let topInset: CGFloat
    let composerHeight: CGFloat
    let uploadProgress: [String: Double]
    let peerIsRecording: Bool
    let scroll: ChatScrollModel
    let onVoicePlayerVisibility: (Bool) -> Void
    let onVoiceMiniPlayerReady: (ChatVoiceMiniPlayerView) -> Void

    @Environment(Router.self) private var router
    @Environment(KeyboardTracker.self) private var keyboard
    @Environment(ChatContextMenuModel.self) private var contextMenu
    @Environment(ChatThreadModel.self) private var thread
    @Environment(BloomManager.self) private var bloomManager

    func makeUIViewController(context: Context) -> ChatMessageCollectionController {
        let controller = ChatMessageCollectionController()
        attach(controller)
        syncOlderPremeasure(controller)
        controller.onLoadOlder = { [weak store] in
            guard let store else { return }
            Task { await store.loadOlder() }
        }
        controller.onDidShow = { [weak store] id in store?.didShowMessage(id) }
        controller.onDelete = { [weak store] item in
            store?.removeItems { $0.id == item.id }
        }
        configureMessageCallbacks(controller)
        configureLinkCallbacks(controller)
        configureVoiceCallbacks(controller)
        let player = controller.voiceMiniPlayer
        DispatchQueue.main.async { onVoiceMiniPlayerReady(player) }
        return controller
    }

    private func configureVoiceCallbacks(_ controller: ChatMessageCollectionController) {
        controller.loadVoiceURL = { @MainActor [weak bloomManager] attachment in
            await ChatVoiceCache.localURL(for: attachment, manager: bloomManager)
        }
        controller.onVoicePlayerVisibilityChanged = onVoicePlayerVisibility
    }

    private func configureMessageCallbacks(_ controller: ChatMessageCollectionController) {
        controller.onForward = { [weak router] item in
            forward(item, router: router)
        }
        controller.onReply = { [weak store, weak keyboard] item in
            guard let store else { return }
            store.beginReply(item)
            keyboard?.focusComposer()
        }
        controller.onOpenThread = { [weak store, weak thread, weak controller] id in
            guard let store else { return }
            openThread(id, store: store, thread: thread, controller: controller)
        }
        controller.onResendUnsent = { [weak store] item in
            guard let store else { return }
            Task { _ = await store.resendUnsent(item) }
        }
        controller.onDeleteUnsent = { [weak store] item in
            guard let store else { return }
            Task { _ = await store.deleteUnsent(item) }
        }
        controller.onDeleteMessage = { [weak store] item, forEveryone in
            guard let store else { return }
            Task { _ = await store.deleteMessage(item.id, forEveryone: forEveryone) }
        }
    }

    private func configureLinkCallbacks(_ controller: ChatMessageCollectionController) {
        controller.onOpenLink = { url in
            guard let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" else { return }
            UIApplication.shared.open(url)
        }
        controller.onOpenMention = { [weak bloomManager, weak router, weak controller] username, renderID in
            Task { @MainActor in
                guard let bloomManager else { return }
                if username == bloomManager.currentUser?.username {
                    controller?.mentionFailed(renderID: renderID)
                    return
                }
                guard let user = await bloomManager.user(username: username),
                      user.id != bloomManager.currentUser?.id
                else {
                    controller?.mentionFailed(renderID: renderID)
                    return
                }
                router?.push(.profile(id: user.id))
            }
        }
        controller.loadPreviewImage = { @MainActor [weak bloomManager] attachment in
            await ChatLinkPreviewImageLoader.load(attachment: attachment, manager: bloomManager)
        }
    }

    private func forward(_ item: MessageItem, router: Router?) {
        // The forward sheet takes over: the composer must not restore its keyboard behind it.
        keyboard.resetContextMenuLock()
        keyboard.dismiss()
        router?.presentModal(.forward(messageID: item.id))
    }

    /// A quote tap opens the message's root thread; the server can resolve a deeper root while
    /// the list loads, so the open thread follows it.
    private func openThread(
        _ id: Int,
        store: MessagesStore,
        thread: ChatThreadModel?,
        controller: ChatMessageCollectionController?
    ) {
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

    private func attach(_ controller: ChatMessageCollectionController) {
        scroll.attachMain(controller)
        controller.onScrollDistance = { [weak scroll, weak controller] distance in
            guard let controller else { return }
            scroll?.update(distance: distance, from: controller)
        }
        controller.keyboard = keyboard
        controller.contextMenu = contextMenu
    }

    private func syncOlderPremeasure(_ controller: ChatMessageCollectionController) {
        guard controller.hookedStore !== store else { return }
        controller.hookedStore = store
        store.prepareOlderPage = { [weak controller] items in
            await controller?.premeasureOlderPage(items)
        }
    }

    func updateUIViewController(_ controller: ChatMessageCollectionController, context: Context) {
        syncOlderPremeasure(controller)
        controller.keyboard = keyboard
        controller.contextMenu = contextMenu
        configureVoiceCallbacks(controller)
        controller.update(makeUpdate())
    }

    private func makeUpdate() -> ChatFeedUpdate {
        ChatFeedUpdate(
            rows: store.rows,
            appearing: store.appearingMessageIDs,
            seenID: store.lastSeenId,
            hasMore: store.hasMore,
            isLoadingOlder: store.isLoadingOlder,
            lifted: contextMenu.liftedRenderID,
            hiddenMessages: Set(thread.sources.keys),
            returnSources: thread.returnSources,
            unsentIDs: store.unsentMessageIDs,
            uploadProgress: uploadProgress,
            peerIsRecording: peerIsRecording,
            accent: accent,
            clearGlass: clearGlass,
            topInset: topInset,
            composerHeight: composerHeight,
            rowChange: ChatFeedUpdate.RowChange(
                revision: store.rowsRevision,
                updates: store.rowUpdates,
                removed: store.removedRowIDs,
                structureChanged: store.rowsStructureChanged,
                typingMorph: store.rowsTypingMorph
            )
        )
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
