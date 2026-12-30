//
//  ChatListView.swift
//  Bloom
//
//  Created by Аскольд on 10.08.2026.
//

import BloomCore
import SkulletX
import SwiftUI

struct ChatListView: View {
    @Environment(Router.self) private var router
    @Environment(BloomManager.self) private var bloomManager
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(AppAccent.storageKey) private var accentRaw = AppAccent.blue.rawValue
    @State private var searchText = ""
    @State private var bottomInset: CGFloat = 0
    @State private var topInset: CGFloat = 0
    @State private var previewWidth: CGFloat = 320

    private var searchQuery: String {
        searchText.trim()
    }

    private var visibleChats: [ChatResponse] {
        let query = searchQuery.lowercased()
        guard !query.isEmpty else { return bloomManager.conversations }

        return bloomManager.conversations.filter { chat in
            let name = chat.recipient?.displayName ?? chat.recipient?.username ?? chat.title ?? ""
            return name.lowercased().contains(query)
        }
    }

    private var activePending: (chatID: Int, message: MessageItem)? {
        guard let store = bloomManager.activeMessagesStore,
              let last = store.data.last, last.id < 0, last.me
        else {
            return nil
        }
        return (store.chatID, last)
    }

    private var snapshot: ChatListSnapshot {
        let pending = activePending
        return ChatListSnapshot(
            chats: visibleChats,
            typingChatIDs: bloomManager.typingChatIDs,
            recordingChatIDs: bloomManager.recordingChatIDs,
            currentUserID: bloomManager.currentUser?.id ?? "",
            activeChatID: pending?.chatID,
            pendingMessage: pending?.message,
            drafts: bloomManager.drafts,
            accent: AppAccent(rawValue: accentRaw) ?? .blue,
            previewWidth: previewWidth,
            reduceMotion: reduceMotion
        )
    }

    var body: some View {
        @Bindable var bloomManager = bloomManager

        // The search field host must live outside `content`: swapping its branches would tear the
        // representable down, and dismantling it removes the search controller mid-typing.
        ZStack {
            content
                .skulletReveal(isLoading: !bloomManager.hasLoadedChats) {
                    ChatListSkeleton()
                }
                // The sweep mask must reach under the tab bar, so the pane ignores that inset and
                // the list puts it back as a content margin.
                .ignoresSafeArea(.container, edges: .bottom)
            ChatSearchField(text: $searchText)
                .frame(width: 0, height: 0)
        }
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ChatListToolbar()
        }
        .task(id: bloomManager.conversations.map(\.id)) {
            await bloomManager.refreshDrafts()
        }
        .task {
            #if DEBUG
                // Probes: open a mock screen so it can be screenshotted on the device.
                if ProcessInfo.processInfo.arguments.contains("-OpenMockChat") {
                    try? await Task.sleep(for: .milliseconds(800))
                    let voiceProbe = ProcessInfo.processInfo.arguments.contains("-MockVoiceStatus")
                    router.push(.chat(id: voiceProbe ? 1 : 1000))
                }
                if ProcessInfo.processInfo.arguments.contains("-OpenMockProfile") {
                    router.push(.profile(id: "user_1"))
                }
                if ProcessInfo.processInfo.arguments.contains("-OpenMockFingerprint") {
                    try? await Task.sleep(for: .milliseconds(800))
                    router.push(.fingerprint(userID: "user_1"))
                }
                if ProcessInfo.processInfo.arguments.contains("-OpenMockForward") {
                    try? await Task.sleep(for: .milliseconds(800))
                    router.push(.chat(id: 1000))
                    try? await Task.sleep(for: .milliseconds(1200))
                    let id = bloomManager.activeMessagesStore?.data.last?.id ?? 0
                    router.presentModal(.forward(messageID: id))
                }
            #endif
        }
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: {
            bottomInset = $0
        }
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: {
            topInset = $0
        }
        .alert("Pin limit", isPresented: $bloomManager.isPinLimitReached) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("You can pin up to 10 chats.")
        }
    }

    @ViewBuilder
    private var content: some View {
        if !searchQuery.isEmpty {
            ChatSearchResultsView(query: searchQuery, chats: visibleChats, bottomInset: bottomInset)
        } else if !visibleChats.isEmpty {
            chats
        } else if bloomManager.hasLoadedChats {
            emptyState
        } else {
            Color.clear
        }
    }

    private var chats: some View {
        ChatListHost(
            snapshot: snapshot,
            topInset: topInset,
            bottomInset: bottomInset,
            bloomManager: bloomManager,
            router: router
        )
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { previewWidth = $0 }
        .ignoresSafeArea()
    }

    private var emptyState: some View {
        ContentUnavailableView {
            VStack(spacing: Theme.spacing.md) {
                Text("🥲")
                    .font(.system(size: 64))

                Text("No chats here yet.")
                    .font(.system(.title2, design: .rounded, weight: .bold))
            }
        } description: {
            Text("Start a chat: tap the button below → add or select a friend.")
        } actions: {
            Button("Start a new chat") {
                router.presentModal(.newMessage)
            }
            .buttonStyle(.glassProminent)
            .tint(Theme.colors.primary)
        }
    }
}
