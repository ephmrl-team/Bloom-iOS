//
//  ChatViewToolbar.swift
//  Bloom
//
//  Created by Аскольд on 12.08.2026.
//

import Foundation
import SwiftUI

struct ChatViewToolbar: ToolbarContent {
    let chat: ChatResponse?
    let chatID: Int
    let idealWidth: CGFloat
    let profileZoom: Namespace.ID
    let threadOpen: Bool
    let onThreadClose: () -> Void
    let onExport: (Int) -> Void

    @ToolbarContentBuilder
    var body: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            ChatViewToolbarUser(chat: chat, profileZoom: profileZoom)
                .frame(minWidth: 0, idealWidth: idealWidth, maxWidth: .infinity, alignment: .leading)
        }
        .sharedBackgroundVisibility(.hidden)

        ToolbarItem(placement: .topBarTrailing) {
            Group {
                if threadOpen {
                    Button(action: onThreadClose) {
                        Image("x.mark")
                            .renderingMode(.template)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 28, height: 28)
                    }
                    .tint(Theme.colors.text)
                    .accessibilityLabel("Close")
                    .accessibilityIdentifier("chatOptionsButton")
                } else {
                    Menu {
                        Button {
                            onExport(chatID)
                        } label: {
                            Label("Export chat", image: "chat.bubble.badge.arrow")
                        }
                    } label: {
                        Image("dots.row")
                            .renderingMode(.template)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 28, height: 28)
                    }
                    .tint(Theme.colors.text)
                    .accessibilityLabel("Chat options")
                    .accessibilityIdentifier("chatOptionsButton")
                }
            }
            .animation(.smooth, value: threadOpen)
        }
    }
}

struct ChatViewToolbarUser: View {
    let chat: ChatResponse?
    let profileZoom: Namespace.ID

    @Environment(BloomManager.self) private var bloomManager
    @Environment(KeyboardTracker.self) private var keyboard
    @Environment(Router.self) private var router

    private var name: String {
        chat?.title ?? chat?.recipient?.displayName ?? chat?.recipient?.username ?? String(localized: "Chat")
    }

    private var avatarID: String {
        chat?.recipient?.id ?? String(chat?.id ?? 0)
    }

    var body: some View {
        Button {
            keyboard.dismiss()
            router.push(.profile(id: avatarID))
        } label: {
            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Chat profile: \(name)")
        .accessibilityIdentifier("chatProfileButton")
    }

    private var content: some View {
        HStack(spacing: Theme.spacing.md) {
            AvatarView(
                size: .md,
                id: avatarID,
                name: name
            )
            .matchedTransitionSource(id: avatarID, in: profileZoom)

            VStack(alignment: .leading, spacing: Theme.spacing.xs) {
                Text(name)
                    .font(.system(.headline, design: .rounded, weight: .semibold))
                    .foregroundStyle(Theme.colors.text)
                    .lineLimit(1)

                ChatPresenceText(
                    isOnline: chat?.online ?? false,
                    isTyping: bloomManager.isTyping(chatID: chat?.id ?? 0),
                    lastSeenAt: chat?.lastSeenAt
                )
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
