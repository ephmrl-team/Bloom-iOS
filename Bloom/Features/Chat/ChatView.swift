//
//  ChatView.swift
//  Bloom
//
import BloomCore
import SwiftUI

struct ChatView: View {
    let chatId: Int
    let profileZoom: Namespace.ID
    @Environment(BloomManager.self) var bloomManager
    @Environment(NetworkMonitor.self) private var networkMonitor
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @State private var lifecycle = ChatLifecycle()
    @State private var keyboard = KeyboardTracker()
    @State private var picker = ChatPickerModel()
    @State private var contextMenu = ChatContextMenuModel()
    @State private var thread = ChatThreadModel()
    @State private var toolbarIdealWidth: CGFloat = 0
    @State var topInset: CGFloat = 0
    @State private var safeAreaBottom: CGFloat = 0
    @State var composerHeight: CGFloat = 0
    @State private var avatarFrame: CGRect = .zero
    @State var scroll = ChatScrollModel()
    @State var mainVoicePlayerVisible = false
    @State var threadVoicePlayerVisible = false
    @State var mainVoiceMiniPlayer: ChatVoiceMiniPlayerView?
    @State var threadVoiceMiniPlayer: ChatVoiceMiniPlayerView?
    @AppStorage(AppAccent.storageKey) private var accentRaw = AppAccent.blue.rawValue
    @AppStorage(ClearGlassSetting.storageKey) var clearGlass = false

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
            safeAreaBottom = bottom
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
            .environment(picker)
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
            .overlay {
                ChatAttachmentPickerOverlay(
                    picker: picker,
                    topInset: topInset,
                    bottomInset: safeAreaBottom,
                    onCameraImage: { image in
                        guard let store = lifecycle.store else { return }
                        ChatAttachmentSender.send(cameraImage: image, store: store, manager: bloomManager)
                    }
                )
                .environment(keyboard)
            }
            .onAppear {
                lifecycle.appear(chatID: chatId, manager: bloomManager)
                keyboard.onPickerDismissRequest = { [weak picker, weak keyboard] in
                    guard let picker, picker.isPresented else { return }
                    picker.restoresKeyboard = false
                    keyboard?.releaseAttachmentPicker()
                    picker.isPresented = false
                }
            }
            .onChange(of: keyboard.keyboardVisibleHeight) { _, height in
                guard height != nil, picker.isPresented else { return }
                picker.restoresKeyboard = false
                keyboard.handOffAttachmentPickerToKeyboard()
                picker.isPresented = false
            }
            .onDisappear {
                keyboard.onPickerDismissRequest = nil
                picker.isPresented = false
                picker.restoresKeyboard = false
                keyboard.releaseAttachmentPicker()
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

    var threadOpen: Bool {
        thread.parentID != nil
    }

    var accent: AppAccent {
        AppAccent(rawValue: accentRaw) ?? .blue
    }
}
