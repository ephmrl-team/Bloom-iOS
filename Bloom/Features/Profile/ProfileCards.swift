//
//  ProfileCards.swift
//  Bloom
//

import SwiftUI

/// "About me" and "Member since", the two fields a peer profile can always show.
struct ProfileDetailsView: View {
    let user: User

    private var bio: String {
        guard let description = user.description, !description.isEmpty else {
            return String(localized: "No bio yet")
        }
        return description
    }

    private var memberSince: String {
        user.date.formatted(.dateTime.day().month(.wide).year())
    }

    var body: some View {
        VStack(spacing: 0) {
            section("About me", text: bio)
            divider
            section("Member since", text: memberSince)
        }
        .profileCard()
    }

    private func section(_ title: LocalizedStringKey, text: String) -> some View {
        VStack(alignment: .leading, spacing: Theme.spacing.micro) {
            Text(title)
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundStyle(Theme.colors.secondaryText)
            Text(text)
                .font(.system(size: 17, weight: .medium, design: .rounded))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, Theme.spacing.md)
        .padding(.horizontal, Theme.spacing.lg)
    }
}

/// The key fingerprint and the chat export entry. The fingerprint opens the verification screen.
struct ProfileLinksView: View {
    let user: User
    let chat: ChatResponse?
    let me: User?
    /// Rough export size of the chat these messages belong to, nil while it is unknown.
    let exportBytes: Int?

    @Environment(Router.self) private var router
    @State private var trust = FingerprintTrustStore.shared

    private var keys: [String] {
        EmojiFingerprint.chatInputs(chat: chat, me: me, peer: user)
    }

    private var emojis: [String] {
        EmojiFingerprint.emojis(for: keys)
    }

    private var isMe: Bool {
        user.id == me?.id
    }

    private var status: FingerprintTrustStore.Status {
        trust.status(for: user.id, currentHex: EmojiFingerprint.hex(for: keys))
    }

    var body: some View {
        VStack(spacing: 0) {
            fingerprintRow
            divider
            exportRow
        }
        .profileCard()
    }

    private var fingerprintRow: some View {
        Button {
            router.presentModal(.fingerprint(userID: user.id))
        } label: {
            row("Fingerprint", chevronGap: Theme.spacing.sm) {
                VStack(alignment: .trailing, spacing: 2) {
                    HStack(spacing: Theme.spacing.sm) {
                        ForEach(Array(emojis.enumerated()), id: \.offset) { _, emoji in
                            Text(emoji)
                                .font(.system(size: 18))
                        }
                    }
                    if !isMe {
                        Text(statusTitle)
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundStyle(statusColor)
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens the encryption fingerprint")
    }

    private var exportRow: some View {
        row("Export chat", chevronGap: Theme.spacing.xs) {
            if let exportBytes {
                Text(verbatim: ChatExport.sizeText(exportBytes))
                    .font(.system(size: 17, weight: .medium, design: .rounded))
                    .foregroundStyle(Theme.colors.secondaryText)
            }
        }
    }

    private var statusTitle: LocalizedStringKey {
        switch status {
        case .unverified:
            return "Unverified"
        case .verified:
            return "Verified"
        case .changed:
            return "Keys changed"
        }
    }

    private var statusColor: Color {
        switch status {
        case .unverified:
            return Theme.colors.secondaryText
        case .verified:
            return Theme.colors.accentGreen
        case .changed:
            return Theme.colors.accentRed
        }
    }

    private func row(
        _ title: LocalizedStringKey,
        chevronGap: CGFloat,
        @ViewBuilder trailing: () -> some View
    ) -> some View {
        HStack(spacing: 0) {
            Text(title)
                .font(.system(size: 17, weight: .medium, design: .rounded))
            Spacer(minLength: Theme.spacing.md)
            trailing()
                .padding(.trailing, chevronGap)
            chevron(color: Theme.colors.secondaryText)
        }
        .padding(.vertical, Theme.spacing.md)
        .padding(.horizontal, Theme.spacing.lg)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
    }
}

/// Red destructive row, waiting for the block API.
struct ProfileBlockView: View {
    var body: some View {
        HStack(spacing: Theme.spacing.sm) {
            Text("Block user")
                .font(.system(size: 17, weight: .medium, design: .rounded))
            Spacer(minLength: Theme.spacing.md)
            chevron(color: Theme.colors.accentRed)
        }
        .foregroundStyle(Theme.colors.accentRed)
        .padding(.vertical, Theme.spacing.md)
        .padding(.horizontal, Theme.spacing.lg)
        .frame(minHeight: 52)
        .profileCard()
    }
}

private extension View {
    func profileCard() -> some View {
        glassEffect(.regular, in: RoundedRectangle(cornerRadius: Theme.radius.xl, style: .continuous))
    }

    var divider: some View {
        Rectangle()
            .fill(Theme.colors.border)
            .frame(height: 1)
    }

    func chevron(color: Color) -> some View {
        Image("chevron.right")
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: 18, height: 18)
            .foregroundStyle(color)
    }
}
