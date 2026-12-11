//
//  ChatListView.swift
//  Bloom
//
//  Created by Аскольд on 10.08.2026.
//

import SkulletX
import SwiftUI

struct ChatListView: View {
    @Environment(Router.self) private var router
    @Environment(BloomManager.self) private var bloomManager
    @State private var searchText = ""
    @State private var bottomInset: CGFloat = 0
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
        .topVariableBlur()
        .task {
            // DEBUG probe: open the first mock chat so the receipt can be screenshotted.
            if ProcessInfo.processInfo.arguments.contains("-OpenMockChat") {
                try? await Task.sleep(for: .milliseconds(800))
                router.push(.chat(id: 1000))
            }
            // DEBUG probe: open a mock profile so the merge into the cutout can be screenshotted.
            if ProcessInfo.processInfo.arguments.contains("-OpenMockProfile") {
                router.push(.profile(id: "user_1"))
            }
            // DEBUG probe: open the fingerprint screen so it can be screenshotted.
            if ProcessInfo.processInfo.arguments.contains("-OpenMockFingerprint") {
                try? await Task.sleep(for: .milliseconds(800))
                router.push(.fingerprint(userID: "user_1"))
            }
            // DEBUG probe: open the forward sheet over a mock chat so it can be screenshotted.
            if ProcessInfo.processInfo.arguments.contains("-OpenMockForward") {
                try? await Task.sleep(for: .milliseconds(800))
                router.push(.chat(id: 1000))
                try? await Task.sleep(for: .milliseconds(1200))
                let id = bloomManager.activeMessagesStore?.data.last?.id ?? 0
                router.presentModal(.forward(messageID: id))
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: {
            bottomInset = $0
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
        List {
            ForEach(visibleChats, id: \.id) { chat in
                ChatsListRowView(chat: chat, previewWidth: previewWidth)
                    .listRowInsets(EdgeInsets())
                    .listRowSeparator(.hidden)
                    .accessibilityIdentifier("chatRow_\(chat.id)")
            }
        }
        .listStyle(.plain)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { previewWidth = $0 }
        .contentMargins(.bottom, bottomInset, for: .scrollContent)
        .scrollContentBackground(.hidden)
        .scrollDismissesKeyboard(.immediately)
        .scrollEdgeEffectHidden(true, for: .all)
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
