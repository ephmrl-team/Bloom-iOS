//
//  ProfileHeaderView.swift
//  Bloom
//

import BloomCore
import SwiftUI

struct ProfileHeaderView: View {
    let user: User
    let chat: ChatResponse?
    let isTyping: Bool
    var isRecording: Bool = false
    let isMe: Bool
    /// Owns the merge geometry; the fading copies below read it so this view never re-renders on scroll.
    let scrollState: ProfileScrollState

    private var name: String {
        user.displayName ?? user.username
    }

    var body: some View {
        VStack(spacing: Theme.spacing.xxl) {
            VStack(spacing: Theme.spacing.lg) {
                // The visible avatar is drawn by the screen so it can shrink into the Dynamic Island.
                Color.clear
                    .frame(width: Theme.profileHeader.avatarSize, height: Theme.profileHeader.avatarSize)
                    .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).midY } action: { midY in
                        scrollState.reportAvatarMidY(midY)
                    }

                VStack(spacing: Theme.spacing.xs) {
                    HeaderName(name: name, scrollState: scrollState)
                    HeaderSubtitle(
                        user: user,
                        chat: chat,
                        isTyping: isTyping,
                        isRecording: isRecording,
                        isMe: isMe,
                        scrollState: scrollState
                    )
                }
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                    scrollState.reportHeaderTextHeight(height)
                }
            }

            if !isMe {
                ProfileHeaderActionsView(user: user, chat: chat)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

/// Keeps the name in the scrolling content until the screen's copy takes over once the gooey merge
/// is complete. The observation lives here so only this tiny view invalidates while scrolling.
private struct HeaderName: View {
    let name: String
    let scrollState: ProfileScrollState

    var body: some View {
        Text(name)
            .font(.system(
                size: Theme.profileHeader.nameFontSize,
                weight: Theme.profileHeader.nameFontWeight,
                design: .rounded
            ))
            .lineLimit(1)
            .truncationMode(.tail)
            .padding(.horizontal, Theme.spacing.sm)
            .opacity(scrollState.nameProgress > 0 ? 0 : 1)
            .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).midY } action: { midY in
                scrollState.reportNameMidY(midY)
            }
    }
}

/// Fades the username and status block out while the name flies into the toolbar.
private struct HeaderSubtitle: View {
    let user: User
    let chat: ChatResponse?
    let isTyping: Bool
    var isRecording: Bool = false
    let isMe: Bool
    let scrollState: ProfileScrollState

    var body: some View {
        HStack(spacing: Theme.spacing.sm) {
            Text("@\(user.username)")
                .lineLimit(1)
                .truncationMode(.tail)

            if !isMe {
                Circle()
                    .fill(Theme.colors.secondaryText)
                    .frame(width: 4, height: 4)

                ChatPresenceText(
                    isOnline: chat?.online ?? false,
                    isTyping: isTyping,
                    lastSeenAt: chat?.lastSeenAt,
                    isRecording: isRecording,
                    fontSize: 16,
                    color: Theme.colors.secondaryText
                )
            }
        }
        .font(.system(size: 16, weight: .medium, design: .rounded))
        .foregroundStyle(Theme.colors.secondaryText)
        .padding(.horizontal, Theme.spacing.sm)
        .opacity(1 - Double(scrollState.nameProgress))
    }
}
