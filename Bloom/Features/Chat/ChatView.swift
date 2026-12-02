//
//  ChatView.swift
//  Bloom
//

import SkulletX
import SwiftUI

struct ChatView: View {
    let chatId: Int
    let profileZoom: Namespace.ID

    @Environment(BloomManager.self) private var bloomManager
    @Environment(\.scenePhase) private var scenePhase
    @State private var store: MessagesStore?
    @State private var keyboard = KeyboardTracker()
    @State private var contextMenu = ChatContextMenuModel()
    @State private var toolbarIdealWidth: CGFloat = 0
    @State private var topInset: CGFloat = 0
    @State private var isAtBottom = true
    @State private var isPinned = true
    @State private var listReady = false
    @State private var scrollPosition = ScrollPosition()
    @State private var anchor = ChatScrollAnchor()

    private var chat: ChatResponse? {
        store?.chat ?? bloomManager.conversations.first { $0.id == chatId }
    }

    var body: some View {
        Group {
            if let store {
                content(store)
                    .environment(store)
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .environment(contextMenu)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.width
        } action: { width in
            toolbarIdealWidth = width
        }
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: {
            keyboard.update(safeAreaBottom: $0)
        }
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: {
            topInset = $0
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ChatViewToolbar(chat: chat, idealWidth: toolbarIdealWidth, profileZoom: profileZoom)
        }
        .environment(keyboard)
        .background {
            KeyboardTrackerHost(tracker: keyboard)
        }
        .onChange(of: contextMenu.liftedRenderID) { _, id in
            if id == nil {
                keyboard.resumeAfterContextMenu()
            }
        }
        .bottomSafeAreaGradient()
        .topVariableBlur()
        .onDisappear {
            if let store {
                bloomManager.deactivateMessagesStore(store)
            }
            keyboard.dismiss()
            keyboard.resetContextMenuLock()
            contextMenu.dismissImmediately()
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active, let store else { return }
            Task { await store.sync() }
        }
        .task {
            guard store == nil else { return }
            let store = bloomManager.makeMessagesStore(chatID: chatId)
            self.store = store
            bloomManager.activateMessagesStore(store)
            await store.load()
        }
    }

    private func content(_ store: MessagesStore) -> some View {
        messages(store)
            .overlay {
                if store.data.isEmpty, !store.isLoading {
                    if store.loadFailed {
                        ContentUnavailableView {
                            Label("Couldn't load messages", systemImage: "exclamationmark.bubble")
                        } description: {
                            Text("Check your connection and try again.")
                        } actions: {
                            Button("Try again") {
                                Task { await store.load() }
                            }
                        }
                    } else {
                        ContentUnavailableView("No messages yet", systemImage: "bubble.left")
                    }
                }
            }
    }

    private func messages(_ store: MessagesStore) -> some View {
        // Read once so a seen-marker update does not invalidate every row.
        let seenID = store.lastSeenId

        return bottomTracking(messageScroll(store, seenID: seenID), store)
            .opacity(listReady ? 1 : 0)
            .skulletReveal(isLoading: store.data.isEmpty && store.isLoading) {
                ChatMessagesSkeleton()
            }
            // The sweep mask has to cover the header, so the pane ignores the top inset and the
            // scroll view puts it back as content margin.
            .ignoresSafeArea(.container, edges: .top)
            .accessibilityIdentifier("chatMessageList")
            .scrollIndicators(.hidden)
            .defaultScrollAnchor(.bottom)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                ChatComposerInset()
                    .disabled(store.data.isEmpty && (store.isLoading || store.loadFailed))
            }
            .ignoresSafeArea(.container, edges: .bottom)
            // Dismissed through the tracker so the keyboard hides with the composer animation; the
            // `.scrollDismissesKeyboard` modes drop it without that animation.
            .onScrollPhaseChange { _, phase in
                if phase == .interacting {
                    keyboard.dismiss()
                }
            }
            // The system edge effect is replaced by `topVariableBlur()` on the screen.
            .scrollEdgeEffectHidden(true, for: .top)
    }

    private func messageScroll(_ store: MessagesStore, seenID: Int) -> some View {
        ScrollView {
            ChatMessageListView(seenID: seenID)
                .padding(.top, topInset)
        }
        // Anchored here too: after a push the outer anchor can land before the inset settles.
        .defaultScrollAnchor(.bottom)
        .scrollPosition($scrollPosition)
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentInsets.bottom } action: { _, inset in
            keyboard.update(contentBottomInset: inset)
        }
        .onScrollGeometryChange(for: CGSize.self) { geometry in
            CGSize(width: geometry.contentOffset.y, height: geometry.contentSize.height)
        } action: { _, size in
            anchor.track(offset: size.width)
            if let target = anchor.grown(to: size.height) {
                scrollPosition.scrollTo(y: target)
            }
            prefetchOlder(store)
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
            keyboard.update(scrollFrame: frame)
        }
        // The newest id, not the count: prepending older messages must not scroll the list.
        .onChange(of: store.data.last?.id) { oldID, newID in
            scrollOnNewMessages(store: store, oldID: oldID, newID: newID)
        }
    }

    /// Keeps the message the user was reading in place while older ones are inserted above it.
    private func loadOlder(_ store: MessagesStore) {
        guard anchor.begin() else { return }
        let count = store.data.count
        Task {
            await store.loadOlder()
            if store.data.count == count {
                anchor.cancel()
            }
        }
    }

    /// Loads the next page whenever the top of the list is on screen, however it got there.
    private func prefetchOlder(_ store: MessagesStore) {
        guard anchor.nearTop, anchor.isIdle, store.hasMore, !store.isLoadingOlder, !store.isLoading,
              !store.data.isEmpty else { return }
        loadOlder(store)
    }

    private func scrollOnNewMessages(
        store: MessagesStore,
        oldID: Int?,
        newID: Int?
    ) {
        guard let newID, newID != oldID else { return }
        // A pending bubble confirmed by the server is not a new message.
        if let oldID, oldID < 0, newID > 0 {
            return
        }
        guard isAtBottom || store.data.last?.me == true else { return }
        // The first batch arrives while the reveal still masks the list: place it at the bottom
        // before it becomes visible, so the swap from the skeleton does not read as a jump.
        guard oldID != nil else {
            Task { @MainActor in
                scrollPosition.scrollTo(edge: .bottom)
                listReady = true
            }
            return
        }
        // Already at the bottom: the list holds its bottom edge, so an animated scroll only doubles
        // the movement and collides with the next message's animation.
        guard !isPinned else {
            scrollPosition.scrollTo(edge: .bottom)
            return
        }
        withAnimation(.smooth(duration: 0.235)) {
            scrollPosition.scrollTo(edge: .bottom)
        }
    }
}

private extension ChatView {
    func bottomTracking(_ view: some View, _ store: MessagesStore) -> some View {
        view
            .onScrollGeometryChange(for: Bool.self) { geometry in
                // The keyboard sits in the content inset, so the offset alone never reports the bottom.
                geometry.contentOffset.y + geometry.contentInsets.bottom
                    >= geometry.contentSize.height - geometry.containerSize.height - 120
            } action: { _, atBottom in
                isAtBottom = atBottom
                if atBottom, !store.data.isEmpty {
                    listReady = true
                }
            }
            .onScrollGeometryChange(for: Bool.self) { geometry in
                // The very bottom, where the content keeps itself in place: an animated scroll there
                // only doubles the movement and collides with the next message's animation.
                geometry.visibleRect.maxY >= geometry.contentSize.height - 1
            } action: { _, pinned in
                isPinned = pinned
            }
            // `hasMore` and the first load both settle without moving the scroll, so the geometry
            // callbacks above never fire for them.
            .onChange(of: store.hasMore) { _, more in
                if more {
                    prefetchOlder(store)
                }
            }
    }
}
