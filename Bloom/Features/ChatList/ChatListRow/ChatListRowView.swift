//
//  ChatListRowView.swift
//  Bloom
//
//  Created by Аскольд on 11.08.2026.
//

import SwiftUI

struct ChatsListRowView: View {
    let chat: ChatResponse
    let previewWidth: CGFloat
    @Environment(BloomManager.self) private var bloomManager

    private func formatTime(from timestamp: Int64?) -> String {
        guard let timestamp else { return "" }
        return Date(timeIntervalSince1970: TimeInterval(timestamp) / 1000)
            .formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
    }

    /// Reuse the open chat's store so the preview shows the same messages, including pending ones.
    private var previewStore: MessagesStore {
        if let active = bloomManager.activeMessagesStore, active.chatID == chat.id {
            return active
        }
        return bloomManager.makeMessagesStore(chatID: chat.id)
    }

    var body: some View {
        let recipientName = chat.recipient?.displayName ?? chat.recipient?.username ?? "Unknown"
        let isTyping = bloomManager.isTyping(chatID: chat.id)
        let lastMsgText = isTyping
            ? String(localized: "typing…")
            : (chat.lastMessage?.content ?? "No messages")
        let timeText = formatTime(from: chat.lastMessage?.timestamp)

        HStack(alignment: .top, spacing: 0) {
            AvatarView(
                size: .lg,
                id: chat.recipient?.id ?? String(chat.id),
                name: recipientName
            )
            .padding(.trailing, Theme.spacing.lg)
            .padding(.vertical, Theme.spacing.md)

            VStack(alignment: .center, spacing: Theme.spacing.sm) {
                HStack(alignment: .firstTextBaseline, spacing: Theme.spacing.xs) {
                    Text(recipientName)
                        .font(.system(.headline, design: .rounded, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    Spacer(minLength: Theme.spacing.xs)

                    Text(timeText)
                        .font(.system(.footnote, design: .rounded, weight: .medium))
                        .foregroundStyle(.secondary)
                }

                HStack(alignment: .firstTextBaseline, spacing: Theme.spacing.xs) {
                    Text(lastMsgText)
                        .font(.system(.subheadline, design: .rounded, weight: .medium))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                        .lineLimit(1)

                    Spacer(minLength: Theme.spacing.xs)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, Theme.spacing.lg)
        .contentShape(.rect)
        .background {
            NavigationLink(value: Route.chat(id: chat.id)) {
                EmptyView()
            }
            .opacity(0)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {} label: {
                Label("Pin", systemImage: "pin.fill")
            }

            Button {} label: {
                Label("Mute", systemImage: "bell.slash.fill")
            }

            Divider()

            Button(role: .destructive) {} label: {
                Label("Delete chat", systemImage: "trash.fill")
            }
            .tint(Theme.colors.red)
        } preview: {
            ChatPreviewView(
                chat: chat,
                store: previewStore,
                width: previewWidth,
                isTyping: isTyping
            )
        }
        .tint(.primary)
    }
}
