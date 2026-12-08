//
//  FingerprintVerifyView.swift
//  Bloom
//

import SwiftUI
import UIKit

/// Fingerprint verification for a chat or a profile: emoji, hex, clipboard check and TOFU state.
struct FingerprintVerifyView: View {
    let userID: String

    @Environment(BloomManager.self) private var bloomManager
    @Environment(Router.self) private var router
    @State private var user: User?
    @State private var loadFailed = false

    private var me: User? {
        bloomManager.currentUser
    }

    private var chat: ChatResponse? {
        bloomManager.conversations.first { $0.recipient?.id == userID }
    }

    private var peer: User? {
        user ?? chat?.recipient ?? (userID == me?.id ? me : nil)
    }

    private var isMe: Bool {
        userID == me?.id
    }

    private var keys: [String] {
        guard let peer else { return [] }
        return EmojiFingerprint.chatInputs(chat: chat, me: me, peer: peer)
    }

    private var title: String {
        guard let peer, !isMe else { return String(localized: "Fingerprint") }
        return peer.displayName ?? peer.username
    }

    var body: some View {
        NavigationStack {
            content
                .toolbarTitle(LocalizedStringKey(title))
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Close") {
                            router.dismissModal()
                        }
                        .font(.system(size: 17, weight: .medium, design: .rounded))
                        .tint(Theme.colors.text)
                    }
                }
        }
        .presentationBackground(Theme.colors.background)
        .task { await load() }
    }

    private var content: some View {
        ScrollView {
            VStack(spacing: Theme.spacing.xxl) {
                if let peer {
                    if keys.isEmpty {
                        Text("No keys available.")
                            .font(.system(size: SettingsLayout.rowFontSize, weight: .regular, design: .rounded))
                            .foregroundStyle(Theme.colors.secondaryText)
                    } else {
                        EncryptionFingerprintCard(
                            emojis: EmojiFingerprint.emojis(for: keys),
                            caption: caption,
                            onCopy: copy
                        )
                        FingerprintHexView(keys: keys)
                        if !isMe {
                            FingerprintTrustSection(
                                userID: userID,
                                currentHex: EmojiFingerprint.hex(for: keys)
                            )
                        }
                        FingerprintKeysSection(user: peer)
                    }
                } else if loadFailed {
                    ContentUnavailableView {
                        Label("Couldn't load profile", image: "cloud")
                    } description: {
                        Text("Check your connection and try again.")
                    } actions: {
                        Button("Try again") {
                            Task { await load() }
                        }
                    }
                } else {
                    ProgressView()
                }
            }
            .padding(.horizontal, Theme.spacing.lg)
            .padding(.vertical, Theme.spacing.xxl)
        }
        .scrollIndicators(.hidden)
        .background(Theme.colors.background)
        .scrollEdgeEffectHidden(true, for: .all)
        .topVariableBlur()
    }

    private var caption: LocalizedStringKey {
        isMe ? "Emoji fingerprint of all your encryption keys" : "Emoji fingerprint of this chat"
    }

    private func copy(_ text: String) {
        UIPasteboard.general.string = text
    }

    private func load() async {
        if isMe, let me {
            user = me
            return
        }
        user = await bloomManager.user(id: userID)
        loadFailed = user == nil
    }
}
