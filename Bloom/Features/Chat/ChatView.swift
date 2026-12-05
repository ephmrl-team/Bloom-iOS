//
//  ChatView.swift
//  Bloom
//

import SwiftUI

struct ChatView: View {
    let chatId: Int
    let profileZoom: Namespace.ID

    @Environment(BloomManager.self) private var bloomManager
    @Environment(NetworkMonitor.self) private var networkMonitor
    @Environment(\.scenePhase) private var scenePhase
    @State private var store: MessagesStore?
    @State private var keyboard = KeyboardTracker()
    @State private var contextMenu = ChatContextMenuModel()
    @State private var toolbarIdealWidth: CGFloat = 0
    @State private var topInset: CGFloat = 0
    @State private var composerHeight: CGFloat = 0
    @AppStorage(AppAccent.storageKey) private var accentRaw = AppAccent.blue.rawValue

    private var chat: ChatResponse? {
        let id = store?.chatID ?? chatId
        return bloomManager.conversations.first { $0.id == id } ?? store?.chat
    }

    private var peerIsTyping: Bool {
        bloomManager.isTyping(chatID: store?.chatID ?? chatId)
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
        .onAppear {
            guard let store else { return }
            store.setPeerTyping(bloomManager.isTyping(chatID: store.chatID))
            guard store.chatID > 0 else { return }
            Task { await bloomManager.openChat(id: store.chatID) }
        }
        .onDisappear {
            let chatID = store?.chatID ?? chatId
            store?.setPeerTyping(false)
            if let store {
                bloomManager.deactivateMessagesStore(store)
            }
            keyboard.dismiss()
            keyboard.resetContextMenuLock()
            contextMenu.dismissImmediately()
            Task { await bloomManager.closeChat(id: chatID) }
        }
        .onChange(of: store?.chatID) { _, chatID in
            guard let chatID, chatID > 0 else { return }
            Task { await bloomManager.openChat(id: chatID) }
        }
        .onChange(of: peerIsTyping) { _, typing in
            store?.setPeerTyping(typing)
        }
        .onChange(of: scenePhase) { _, phase in
            guard let store else { return }

            switch phase {
            case .active:
                Task {
                    await bloomManager.openChat(id: store.chatID)
                    await store.sync()
                }
            case .inactive, .background:
                Task { await bloomManager.closeChat(id: store.chatID) }
            @unknown default:
                break
            }
        }
        .onChange(of: networkMonitor.isOnline) { _, online in
            guard online, let store else { return }

            Task {
                await store.sync()
                if store.hasMore {
                    await store.loadOlder()
                }
            }
        }
        .task {
            guard store == nil else { return }
            let store = bloomManager.makeMessagesStore(chatID: chatId)
            self.store = store
            bloomManager.activateMessagesStore(store)
            store.setPeerTyping(bloomManager.isTyping(chatID: store.chatID))
            if store.chatID > 0 {
                await bloomManager.openChat(id: store.chatID)
            }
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
        ZStack {
            if store.data.isEmpty, store.isLoading {
                ChatMessagesSkeleton()
                    .ignoresSafeArea()
            } else {
                ChatMessageCollectionView(
                    store: store,
                    accent: AppAccent(rawValue: accentRaw) ?? .blue,
                    topInset: topInset,
                    composerHeight: composerHeight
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
