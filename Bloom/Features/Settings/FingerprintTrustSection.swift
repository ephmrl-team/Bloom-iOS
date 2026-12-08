//
//  FingerprintTrustSection.swift
//  Bloom
//

import SwiftUI

/// Trust-on-first-use state for a peer fingerprint, with a way to mark or reset it.
struct FingerprintTrustSection: View {
    let userID: String
    let currentHex: String

    @State private var trust = FingerprintTrustStore.shared

    private var status: FingerprintTrustStore.Status {
        trust.status(for: userID, currentHex: currentHex)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.spacing.md) {
            HStack(spacing: Theme.spacing.sm) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 10, height: 10)
                Text(statusTitle)
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                Spacer(minLength: 0)
            }

            if status == .changed {
                Text("Encryption keys changed — verify again")
                    .font(.system(size: 15, weight: .medium, design: .rounded))
                    .foregroundStyle(Theme.colors.accentRed)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button(action: toggle) {
                Text(status == .verified ? "Reset verification" : "Mark as verified")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(Theme.colors.text)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(
                        Theme.colors.background,
                        in: RoundedRectangle(cornerRadius: Theme.radius.sm, style: .continuous)
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(Theme.spacing.lg)
        .background(
            Theme.colors.foreground,
            in: RoundedRectangle(cornerRadius: Theme.radius.xl, style: .continuous)
        )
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

    private func toggle() {
        if status == .verified {
            trust.reset(userID: userID)
        } else {
            trust.markVerified(userID: userID, hex: currentHex)
        }
    }
}
