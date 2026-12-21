//
//  ProfileCards.swift
//  Bloom
//

import BloomCore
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
        SettingsCard {
            section("About me", text: bio)
            SettingsCardDivider(hasIcon: false)
            section("Member since", text: memberSince)
        }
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
    let destination: FingerprintDestination
    let onExport: (() -> Void)?

    @State private var trust = FingerprintTrustStore.shared
    @State private var emojis: [String] = []
    @State private var hex = ""

    /// SHA-256 of the keys is expensive; it is computed once per participant set, never in `body`.
    private var fingerprintKey: String {
        "\(user.id)|\(chat?.chatFingerprint ?? "")|\(me?.id ?? "")"
    }

    private var isMe: Bool {
        user.id == me?.id
    }

    private var showsExport: Bool {
        !isMe && chat != nil && onExport != nil
    }

    private var status: FingerprintTrustStore.Status {
        trust.status(for: user.id, currentHex: hex)
    }

    var body: some View {
        SettingsCard {
            fingerprintLink
            if showsExport {
                SettingsCardDivider(hasIcon: false)
                exportRow
            }
        }
        .task(id: fingerprintKey) {
            let keys = EmojiFingerprint.chatInputs(chat: chat, me: me, peer: user)
            emojis = EmojiFingerprint.emojis(for: keys)
            hex = EmojiFingerprint.hex(for: keys)
        }
    }

    private var fingerprintLink: some View {
        Group {
            switch destination {
            case .chat:
                NavigationLink(value: Route.fingerprint(userID: user.id)) {
                    fingerprintLabel
                }
            case .settings:
                NavigationLink(value: SettingsRoute.fingerprint(id: user.id)) {
                    fingerprintLabel
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens the encryption fingerprint")
    }

    private var fingerprintLabel: some View {
        SettingsRowView(title: "Fingerprint") {
            HStack(spacing: SettingsLayout.menuChevronSpacing) {
                statusMark
                emojiRow
                SettingsChevron()
            }
        }
        .settingsCardRow()
        .contentShape(Rectangle())
    }

    private var emojiRow: some View {
        HStack(spacing: Theme.spacing.sm) {
            ForEach(Array(emojis.enumerated()), id: \.offset) { _, emoji in
                Text(emoji)
                    .font(.system(size: 16))
            }
        }
    }

    @ViewBuilder
    private var statusMark: some View {
        if !isMe {
            switch status {
            case .unverified:
                EmptyView()
            case .verified:
                statusIcon("checkmark", color: Theme.colors.primary)
            case .changed:
                statusIcon("shield", color: Theme.colors.orange)
                    .accessibilityLabel("Keys changed")
            }
        }
    }

    private func statusIcon(_ name: String, color: Color) -> some View {
        Image(name)
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: 18, height: 18)
            .foregroundStyle(color)
    }

    private var exportRow: some View {
        Button {
            onExport?()
        } label: {
            SettingsRowView(title: "Export chat") {
                if let exportBytes {
                    SettingsRowValue(value: ChatExport.sizeText(exportBytes))
                } else {
                    SettingsChevron()
                }
            }
            .settingsCardRow()
        }
        .buttonStyle(.plain)
    }
}
