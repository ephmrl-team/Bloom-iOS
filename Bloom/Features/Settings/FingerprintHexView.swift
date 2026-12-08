//
//  FingerprintHexView.swift
//  Bloom
//

import SwiftUI
import UIKit

/// The full 256-bit fingerprint as grouped hex, with copy and clipboard verification.
struct FingerprintHexView: View {
    let keys: [String]

    private enum ClipboardResult {
        case match
        case mismatch
        case empty
    }

    @State private var copied = false
    @State private var result: ClipboardResult?

    private var hex: String {
        EmojiFingerprint.hex(for: keys)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.spacing.md) {
            header
            Text(verbatim: EmojiFingerprint.formattedHex(for: keys))
                .font(.system(size: 14, weight: .regular, design: .monospaced))
                .foregroundStyle(Theme.colors.text)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            verifyButton
            if let result {
                resultLabel(result)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.spacing.lg)
        .background(
            Theme.colors.foreground,
            in: RoundedRectangle(cornerRadius: Theme.radius.xl, style: .continuous)
        )
    }

    private var header: some View {
        HStack(spacing: Theme.spacing.sm) {
            Text("Hex fingerprint")
                .font(.system(size: 15, weight: .medium, design: .rounded))
                .foregroundStyle(Theme.colors.secondaryText)
            Spacer(minLength: Theme.spacing.md)
            copyButton
        }
    }

    private var copyButton: some View {
        Button {
            UIPasteboard.general.string = hex
            copied = true
            Task {
                try? await Task.sleep(for: .seconds(1.5))
                copied = false
            }
        } label: {
            Image(copied ? "checkmark" : "doc.on.doc")
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: SettingsLayout.copyIconSize, height: SettingsLayout.copyIconSize)
                .foregroundStyle(Theme.colors.secondaryText)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(copied ? Text("Copied") : Text("Copy"))
    }

    private var verifyButton: some View {
        Button {
            verify()
        } label: {
            Text("Verify from clipboard")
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

    private func resultLabel(_ result: ClipboardResult) -> some View {
        HStack(spacing: Theme.spacing.xs) {
            Image(result == .match ? "checkmark" : "x.mark")
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: 16, height: 16)
            Text(resultText(result))
                .font(.system(size: 15, weight: .medium, design: .rounded))
        }
        .foregroundStyle(resultColor(result))
    }

    private func resultText(_ result: ClipboardResult) -> LocalizedStringKey {
        switch result {
        case .match:
            return "Matches"
        case .mismatch:
            return "Does not match"
        case .empty:
            return "Clipboard is empty."
        }
    }

    private func resultColor(_ result: ClipboardResult) -> Color {
        switch result {
        case .match:
            return Theme.colors.accentGreen
        case .mismatch:
            return Theme.colors.accentRed
        case .empty:
            return Theme.colors.secondaryText
        }
    }

    private func verify() {
        guard let text = UIPasteboard.general.string, !text.isEmpty else {
            result = .empty
            return
        }
        result = EmojiFingerprint.matchesClipboard(text, keys: keys) ? .match : .mismatch
    }
}
