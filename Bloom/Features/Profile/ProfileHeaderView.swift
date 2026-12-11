//
//  ProfileHeaderView.swift
//  Bloom
//

import SwiftUI

struct ProfileHeaderView: View {
    let user: User
    let chat: ChatResponse?
    let isTyping: Bool
    let isMe: Bool
    /// Fades the name out once the screen flies its own copy into the toolbar.
    let nameOpacity: Double
    /// Fades the username and status block out on the same clock as the avatar merge.
    let subtitleOpacity: Double
    /// Reports the avatar slot's global midY so the screen can fly the avatar up to the island.
    let onAvatarMidY: (CGFloat) -> Void
    /// Reports the name's global midY so the flying copy starts exactly where the header name sits.
    let onNameMidY: (CGFloat) -> Void

    @Environment(BloomManager.self) private var bloomManager

    private var name: String {
        user.displayName ?? user.username
    }

    private var muteTitle: LocalizedStringKey {
        chat?.isMuted == true ? "Unmute" : "Mute"
    }

    private var canMute: Bool {
        chat != nil
    }

    var body: some View {
        VStack(spacing: Theme.spacing.xxl) {
            VStack(spacing: Theme.spacing.lg) {
                // The visible avatar is drawn by the screen so it can shrink into the Dynamic Island.
                Color.clear
                    .frame(width: Theme.profileHeader.avatarSize, height: Theme.profileHeader.avatarSize)
                    .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).midY } action: { onAvatarMidY($0) }

                VStack(spacing: Theme.spacing.micro) {
                    Text(name)
                        .font(.system(size: Theme.profileHeader.nameFontSize, weight: .bold, design: .rounded))
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .padding(.horizontal, Theme.spacing.sm)
                        .opacity(nameOpacity)
                        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).midY } action: { onNameMidY($0) }

                    subtitle
                }
            }

            if !isMe {
                actions
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var subtitle: some View {
        HStack(spacing: Theme.spacing.sm) {
            Text("@\(user.username)")
                .lineLimit(1)
                .truncationMode(.tail)

            Circle()
                .fill(Theme.colors.secondaryText)
                .frame(width: 4, height: 4)

            ChatPresenceText(
                isOnline: chat?.online ?? false,
                isTyping: isTyping,
                lastSeenAt: chat?.lastSeenAt,
                fontSize: 16,
                color: Theme.colors.secondaryText
            )
        }
        .font(.system(size: 16, weight: .medium, design: .rounded))
        .foregroundStyle(Theme.colors.secondaryText)
        .padding(.horizontal, Theme.spacing.sm)
        .opacity(subtitleOpacity)
    }

    private var actions: some View {
        HStack(spacing: 0) {
            action(image: Image("waveform"), title: "Call")
            action(image: Image("bell"), title: muteTitle, isAccessible: canMute)
                .contentShape(.rect)
                .onTapGesture(perform: toggleMute)
                .accessibilityAddTraits(.isButton)
                .accessibilityLabel(Text(muteTitle))
            action(image: Image("magnifyingglass"), title: "Search")
        }
        .frame(maxWidth: .infinity)
    }

    private func action(
        image: Image,
        title: LocalizedStringKey,
        isAccessible: Bool = false
    ) -> some View {
        VStack(spacing: Theme.spacing.micro) {
            image
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(
                    width: Theme.profileHeader.actionIconSize,
                    height: Theme.profileHeader.actionIconSize
                )
                .foregroundStyle(Theme.colors.text)
                .frame(width: Theme.profileHeader.actionSize, height: Theme.profileHeader.actionSize)
                .glassEffect(.regular.interactive(), in: .circle)

            Text(title)
                .font(.system(size: 14, weight: .medium, design: .rounded))
        }
        .frame(maxWidth: .infinity)
        .accessibilityHidden(!isAccessible)
    }

    private func toggleMute() {
        guard let chat else { return }
        Task { await bloomManager.setChatMuted(chatID: chat.id, isMuted: !chat.isMuted) }
    }
}
