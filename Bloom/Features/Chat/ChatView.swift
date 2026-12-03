//
//  ChatView.swift
//  Bloom
//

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
    @State private var composerHeight: CGFloat = 0
    @AppStorage(AppAccent.storageKey) private var accentRaw = AppAccent.blue.rawValue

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
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: { bottom in
            keyboard.update(safeAreaBottom: bottom)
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

    /// The composer's exact height above the screen edge: footer, its paddings and the keyboard.
    private var feedBottomInset: CGFloat {
        composerHeight
            + Theme.spacing.md
            + KeyboardTracker.bottomInset(for: keyboard.visibleHeight == nil ? 0 : 1)
            + (keyboard.visibleHeight ?? 0)
    }

    private func messages(_ store: MessagesStore) -> some View {
        ZStack {
            if store.data.isEmpty, store.isLoading {
                ChatMessagesSkeleton()
                    .ignoresSafeArea()
            } else {
                ChatMessageCollectionView(
                    store: store,
                    accent: AppAccent(rawValue: accentRaw) ?? .blue,
                    topInset: topInset,
                    bottomInset: feedBottomInset
                )
                .ignoresSafeArea()
                .accessibilityIdentifier("chatMessageList")
                .scrollEdgeEffectHidden(true, for: .all)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            ChatComposerInset { height in
                composerHeight = height
            }
            .disabled(store.data.isEmpty && (store.isLoading || store.loadFailed))
        }
        .ignoresSafeArea(.container, edges: .bottom)
    }
}
