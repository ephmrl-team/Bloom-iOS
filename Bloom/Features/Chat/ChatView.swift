//
//  ChatView.swift
//  Bloom
//
import BloomCore
import SwiftUI

struct ChatView: View {
    let chatId: Int
    let profileZoom: Namespace.ID
    @Environment(BloomManager.self) private var bloomManager
    @Environment(NetworkMonitor.self) private var networkMonitor
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lifecycle = ChatLifecycle()
    @State private var keyboard = KeyboardTracker()
    @State private var contextMenu = ChatContextMenuModel()
    @State private var thread = ChatThreadModel()
    @State private var toolbarIdealWidth: CGFloat = 0
    @State private var topInset: CGFloat = 0
    @State private var composerHeight: CGFloat = 0
    @State private var avatarFrame: CGRect = .zero
    @State private var scroll = ChatScrollModel()
    @State private var mainVoicePlayerVisible = false
    @State private var threadVoicePlayerVisible = false
    @State private var mainVoiceMiniPlayer: ChatVoiceMiniPlayerView?
    @State private var threadVoiceMiniPlayer: ChatVoiceMiniPlayerView?
    @AppStorage(AppAccent.storageKey) private var accentRaw = AppAccent.blue.rawValue
    @AppStorage(ClearGlassSetting.storageKey) private var clearGlass = false
    private var store: MessagesStore? {
        lifecycle.store
    }

    private var chat: ChatResponse? {
        bloomManager.conversations.first { $0.id == (store?.chatID ?? chatId) } ?? store?.chat
    }

    private var avatarSource: AvatarSource {
        let recipient = chat?.recipient
        let name = chat?.title ?? recipient?.displayName ?? recipient?.username ?? String(localized: "Chat")
        return AvatarSource(
            id: recipient?.id ?? String(chat?.id ?? 0),
            name: name,
            seed: recipient?.username ?? "",
            image: recipient?.avatar,
            thumbhash: recipient?.avatarThumbhash
        )
    }

    private var threadOpen: Bool {
        thread.parentID != nil
    }

    private var accent: AppAccent {
        AppAccent(rawValue: accentRaw) ?? .blue
    }

    private var scaffold: some View {
        Group {
            if let store {
                content(store)
                    .environment(store)
            } else {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .environment(contextMenu)
        .environment(thread)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.width
        } action: { width in
            toolbarIdealWidth = width
        }
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: { bottom in
            keyboard.update(safeAreaBottom: bottom)
        }
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { topInset = $0 }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            toolbar
        }
    }

    var body: some View {
        scaffold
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
            .topVariableBlur(
                extraHeight: mainVoicePlayerVisible || threadVoicePlayerVisible ? ChatVoiceMiniPlayerView
                    .totalHeight : 0
            )
            .overlay(alignment: .top) {
                ChatVoiceMiniPlayerOverlay(
                    main: mainVoiceMiniPlayer, thread: threadVoiceMiniPlayer,
                    mainVisible: mainVoicePlayerVisible, threadVisible: threadVoicePlayerVisible
                )
                .padding(.top, ChatVoiceMiniPlayerView.topOffset)
            }
            .overlay {
                if avatarFrame.width > 0 {
                    ChatAvatarZoomAnchor(
                        avatar: avatarSource,
                        avatarFrame: avatarFrame,
                        profileZoom: profileZoom
                    )
                }
            }
            .onAppear {
                lifecycle.appear(chatID: chatId, manager: bloomManager)
            }
            .onDisappear {
                keyboard.dismiss()
                keyboard.resetContextMenuLock()
                contextMenu.dismissImmediately()
                thread.close()
                lifecycle.disappear(manager: bloomManager, fallbackChatID: chatId)
            }
            .onChange(of: store?.chatID) { _, chatID in
                lifecycle.chatIDChanged(chatID, manager: bloomManager)
            }
            .onChange(of: bloomManager.isTyping(chatID: store?.chatID ?? chatId)) { _, typing in
                store?.setPeerTyping(typing)
            }
            .onChange(of: bloomManager.isRecording(chatID: store?.chatID ?? chatId)) { _, recording in
                store?.setPeerRecording(recording)
            }
            .onChange(of: thread.parentID) { _, id in
                threadDidChange(id)
            }
            .onChange(of: scenePhase) { _, phase in lifecycle.scenePhaseChanged(phase, manager: bloomManager) }
            .onChange(of: networkMonitor.isOnline) { _, online in lifecycle.networkChanged(isOnline: online) }
            .onChange(of: networkMonitor.networkChangeCount) { _, _ in
                lifecycle.networkChanged(isOnline: networkMonitor.isOnline)
            }
    }

    private func threadDidChange(_ id: Int?) {
        store?.threadRootID = id
        if id == nil {
            store?.cancelReply()
        } else if store?.replyTarget != nil {
            keyboard.focusComposer()
        } else {
            keyboard.dismiss()
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ChatViewToolbar(
            chat: chat,
            chatID: store?.chatID ?? chatId,
            idealWidth: toolbarIdealWidth,
            threadOpen: threadOpen,
            hidesAvatar: avatarFrame.width > 0,
            onThreadClose: { thread.close() },
            onAvatarFrame: { avatarFrame = $0 }
        )
    }

    private func content(_ store: MessagesStore) -> some View {
        messages(store)
            .overlay {
                if !store.hasMessages, !store.isLoading {
                    if store.loadFailed {
                        ContentUnavailableView {
                            Label("Couldn't load messages", systemImage: "exclamationmark.bubble")
                        } description: {
                            Text("Check your connection and try again.")
                        } actions: {
                            Button("Try again") { Task { await store.load() } }
                        }
                    } else {
                        ContentUnavailableView("No messages yet", systemImage: "bubble.left")
                    }
                }
            }
    }
}

extension ChatView {
    private func messages(_ store: MessagesStore) -> some View {
        feed(store)
            .overlay {
                ChatThreadOverlay(
                    store: store,
                    accent: accent,
                    topInset: topInset,
                    composerHeight: composerHeight,
                    uploadProgress: bloomManager.mediaUploadProgress,
                    peerIsRecording: store.peerIsRecording,
                    scroll: scroll,
                    onVoicePlayerVisibility: { visible in
                        withAnimation(reduceMotion ? nil : .smooth(duration: 0.235)) {
                            threadVoicePlayerVisible = visible
                        }
                    },
                    onVoiceMiniPlayerReady: { threadVoiceMiniPlayer = $0 }
                )
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                ChatComposerInset(scroll: scroll) { composerHeight = $0 }
                    .disabled(!store.hasMessages && (store.isLoading || store.loadFailed))
            }
            .ignoresSafeArea(.container, edges: .bottom)
    }

    private func setMainVoiceVisible(_ visible: Bool) {
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.235)) {
            mainVoicePlayerVisible = visible
        }
    }

    @ViewBuilder
    private func feed(_ store: MessagesStore) -> some View {
        if !store.hasMessages, store.isLoading {
            ChatMessagesSkeleton()
                .ignoresSafeArea()
        } else {
            ChatMessageCollectionView(
                store: store,
                accent: accent,
                clearGlass: clearGlass,
                topInset: topInset,
                composerHeight: composerHeight,
                uploadProgress: bloomManager.mediaUploadProgress,
                peerIsRecording: store.peerIsRecording,
                scroll: scroll,
                onVoicePlayerVisibility: setMainVoiceVisible,
                onVoiceMiniPlayerReady: { mainVoiceMiniPlayer = $0 }
            )
            .ignoresSafeArea()
            .accessibilityIdentifier("chatMessageList")
            .scrollEdgeEffectHidden(true, for: .all)
            // The chat behind a thread is blurred and darkened; no extra backdrop layer.
            .blur(radius: threadOpen ? 11 : 0)
            .opacity(threadOpen ? 0.5 : 1)
            .animation(reduceMotion ? nil : .smooth(duration: 0.5), value: threadOpen)
        }
    }
}
