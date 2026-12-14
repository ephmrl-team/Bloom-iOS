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

    @State private var isReportPresented = false
    @State private var isBlockDialogPresented = false
    @State private var isBlocked: Bool
    @State private var reportReason = ""

    init(
        user: User,
        chat: ChatResponse?,
        isTyping: Bool,
        isMe: Bool,
        nameOpacity: Double,
        subtitleOpacity: Double,
        onAvatarMidY: @escaping (CGFloat) -> Void,
        onNameMidY: @escaping (CGFloat) -> Void
    ) {
        self.user = user
        self.chat = chat
        self.isTyping = isTyping
        self.isMe = isMe
        self.nameOpacity = nameOpacity
        self.subtitleOpacity = subtitleOpacity
        self.onAvatarMidY = onAvatarMidY
        self.onNameMidY = onNameMidY
        _isBlocked = State(initialValue: user.isBlocked)
    }

    private var name: String {
        user.displayName ?? user.username
    }

    private var muteTitle: LocalizedStringKey {
        chat?.isMuted == true ? "Unmute" : "Mute"
    }

    private var canMute: Bool {
        chat != nil
    }

    private var blockTitle: LocalizedStringKey {
        isBlocked ? "Unblock" : "Block"
    }

    private var blockTint: Color {
        isBlocked ? Theme.colors.text : Theme.colors.accentRed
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
        .alert("Block user?", isPresented: $isBlockDialogPresented) {
            Button("Block", role: .destructive) { block() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("You will no longer see messages from this person.")
        }
        .alert("Report user", isPresented: $isReportPresented) {
            TextField("Reason", text: $reportReason)
            Button("Send") { report() }
            Button("Cancel", role: .cancel) { reportReason = "" }
        } message: {
            Text("The report goes to the Bloom team. \(name) is not told about it.")
        }
        .onChange(of: user.isBlocked) { _, newValue in
            isBlocked = newValue
        }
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
            action(image: Image("shield"), title: "Report", tint: Theme.colors.accentRed, isAccessible: true)
                .contentShape(.rect)
                .onTapGesture { isReportPresented = true }
                .accessibilityAddTraits(.isButton)
                .accessibilityLabel(Text("Report"))

            action(
                image: Image(chat?.isMuted == true ? "bell.slashed" : "bell"),
                title: muteTitle,
                isAccessible: canMute,
                iconID: chat?.isMuted == true ? "muted" : "unmuted"
            )
            .contentShape(.rect)
            .onTapGesture(perform: toggleMute)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(Text(muteTitle))

            action(image: Image("x.circle"), title: blockTitle, tint: blockTint, isAccessible: true)
                .contentShape(.rect)
                .onTapGesture {
                    if isBlocked {
                        unblock()
                    } else {
                        isBlockDialogPresented = true
                    }
                }
                .accessibilityAddTraits(.isButton)
                .accessibilityLabel(Text(blockTitle))
        }
        .frame(maxWidth: .infinity)
    }

    private func action(
        image: Image,
        title: LocalizedStringKey,
        tint: Color = Theme.colors.text,
        isAccessible: Bool = false,
        iconID: String = ""
    ) -> some View {
        VStack(spacing: Theme.spacing.micro) {
            ZStack {
                image
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(
                        width: Theme.profileHeader.actionIconSize,
                        height: Theme.profileHeader.actionIconSize
                    )
                    .id(iconID)
                    .transition(.blurReplace)
            }
            .frame(width: Theme.profileHeader.actionSize, height: Theme.profileHeader.actionSize)
            .foregroundStyle(tint)
            .glassEffect(.regular.interactive(), in: .circle)
            .animation(.smooth, value: iconID)

            Text(title)
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundStyle(tint)
                .contentTransition(.numericText())
                .animation(.smooth, value: title)
        }
        .frame(maxWidth: .infinity)
        .accessibilityHidden(!isAccessible)
    }

    private func toggleMute() {
        guard let chat else { return }
        Task { await bloomManager.setChatMuted(chatID: chat.id, isMuted: !chat.isMuted) }
    }

    private func block() {
        Task {
            if await bloomManager.blockUser(id: user.id) {
                isBlocked = true
            }
        }
    }

    private func unblock() {
        Task {
            if await bloomManager.unblockUser(id: user.id) {
                isBlocked = false
            }
        }
    }

    private func report() {
        let reason = reportReason.trimmingCharacters(in: .whitespacesAndNewlines)
        reportReason = ""
        guard !reason.isEmpty else { return }
        Task { await bloomManager.reportUser(id: user.id, reason: reason) }
    }
}
