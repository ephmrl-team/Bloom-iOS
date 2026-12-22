//
//  ChatThreadList.swift
//  Bloom
//

import BloomCore
import SwiftUI
import UIKit

/// One thread in the feed's own UIKit list, so the replies look exactly like the chat.
struct ChatThreadList: UIViewControllerRepresentable {
    let store: MessagesStore
    let parentID: Int
    let accent: AppAccent
    let topInset: CGFloat
    let composerHeight: CGFloat
    let keyboard: KeyboardTracker
    /// Window frames of the same bubbles in the feed, so the thread's copies fly out of them.
    let sources: [Int: CGRect]
    /// Reply to a bubble without leaving the thread; the shared composer stays open.
    let onReply: (MessageItem) -> Void
    let onClose: () -> Void

    @Environment(ChatContextMenuModel.self) private var contextMenu
    @Environment(ChatThreadModel.self) private var thread
    @Environment(Router.self) private var router
    @Environment(BloomManager.self) private var bloomManager
    @AppStorage(ClearGlassSetting.storageKey) private var clearGlass = false

    func makeCoordinator() -> Coordinator {
        Coordinator(onClose: onClose)
    }

    func makeUIViewController(context: Context) -> ChatMessageCollectionController {
        let controller = ChatMessageCollectionController()
        controller.glassIncoming = true
        thread.controller = controller
        controller.hidesReplyChrome = true
        controller.animatesEntrance = true
        controller.keyboard = keyboard
        controller.contextMenu = contextMenu
        controller.transferSources = sources
        controller.onReply = { item in
            onReply(item)
            keyboard.focusComposer()
        }
        controller.onForward = { [weak router] item in
            forward(item, router: router)
        }
        configureLinkCallbacks(controller)
        context.coordinator.collectionView = controller.collectionView
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.close))
        tap.cancelsTouchesInView = false
        tap.delegate = context.coordinator
        controller.collectionView.addGestureRecognizer(tap)
        return controller
    }

    func updateUIViewController(_ controller: ChatMessageCollectionController, context: Context) {
        context.coordinator.onClose = onClose
        configureCallbacks(controller)
        refreshRows(context)
        controller.update(makeUpdate(context))
    }

    private func configureCallbacks(_ controller: ChatMessageCollectionController) {
        controller.contextMenu = contextMenu
        controller.transferSources = sources
        controller.onReply = { item in
            onReply(item)
            keyboard.focusComposer()
        }
        controller.onForward = { [weak router] item in
            forward(item, router: router)
        }
        configureLinkCallbacks(controller)
    }

    private func configureLinkCallbacks(_ controller: ChatMessageCollectionController) {
        controller.onOpenLink = { url in
            guard let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" else { return }
            UIApplication.shared.open(url)
        }
        controller.onOpenMention = { [weak bloomManager, weak router] username in
            Task { @MainActor in
                guard let user = await bloomManager?.user(username: username) else { return }
                router?.push(.profile(id: user.id))
            }
        }
        controller.loadPreviewImage = { [weak bloomManager] attachment in
            await ChatLinkPreviewImageLoader.load(attachment: attachment, manager: bloomManager)
        }
    }

    private func refreshRows(_ context: Context) {
        let revision = store.rowsRevision
        guard context.coordinator.appliedRevision != revision || context.coordinator.parentID != parentID else {
            return
        }
        context.coordinator.appliedRevision = revision
        context.coordinator.parentID = parentID
        context.coordinator.rows = MessageGrouping.rows(from: items(parentID: parentID))
        context.coordinator.localRevision += 1
    }

    private func makeUpdate(_ context: Context) -> ChatFeedUpdate {
        ChatFeedUpdate(
            rows: context.coordinator.rows,
            appearing: [],
            seenID: store.lastSeenId,
            hasMore: false,
            isLoadingOlder: false,
            lifted: contextMenu.liftedRenderID,
            accent: accent,
            clearGlass: clearGlass,
            topInset: topInset,
            composerHeight: composerHeight,
            rowChange: ChatFeedUpdate.RowChange(
                revision: context.coordinator.localRevision,
                updates: nil,
                removed: [],
                structureChanged: true,
                typingMorph: false
            )
        )
    }

    private func items(parentID: Int) -> [MessageItem] {
        let parent = store.data.first { $0.id == parentID }
        // The server stores threads flat: every reply points at the root, even a reply to a reply.
        let replies = store.data.filter { $0.threadID == parentID && $0.id != parentID && !$0.isTyping }
        return (parent.map { [$0] } ?? []) + replies
    }

    private func forward(_ item: MessageItem, router: Router?) {
        keyboard.resetContextMenuLock()
        keyboard.dismiss()
        router?.presentModal(.forward(messageID: item.id))
    }

    /// A tap on the empty space between bubbles closes the thread; taps on bubbles do not.
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var onClose: () -> Void
        weak var collectionView: UICollectionView?
        var appliedRevision = Int.min
        var parentID: Int?
        var rows: [MessageRow] = []
        var localRevision = 0

        init(onClose: @escaping () -> Void) {
            self.onClose = onClose
        }

        @objc func close() {
            onClose()
        }

        func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            touch.view === collectionView
        }
    }
}
