//
//  FingerprintKeysSection.swift
//  Bloom
//

import SwiftUI
import UIKit

/// Expandable public keys. They identify the device and are safe to share.
struct FingerprintKeysSection: View {
    let user: User

    @State private var isExpanded = false
    @State private var copiedKey: String?

    private var rows: [KeyRow] {
        [
            KeyRow(id: "ml-kem", title: "ML-KEM-768 Key", key: user.mlKem768PublicKey),
            KeyRow(id: "x448", title: "X448 Key", key: user.x448PublicKey),
            KeyRow(id: "ed448", title: "Ed448 Key", key: user.ed448PublicKey),
        ].filter { !$0.key.isEmpty }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.spacing.md) {
            disclosure
            Text("These keys identify your device. They are public and safe to share.")
                .font(.system(size: 15, weight: .medium, design: .rounded))
                .foregroundStyle(Theme.colors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)

            if isExpanded {
                ForEach(rows) { row in
                    keyRow(row)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.spacing.lg)
        .background(
            Theme.colors.foreground,
            in: RoundedRectangle(cornerRadius: Theme.radius.xl, style: .continuous)
        )
    }

    private var disclosure: some View {
        Button {
            withAnimation(.smooth(duration: 0.25)) {
                isExpanded.toggle()
            }
        } label: {
            HStack(spacing: Theme.spacing.sm) {
                Text("Public keys")
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                Spacer(minLength: Theme.spacing.md)
                Image(isExpanded ? "chevron.top" : "chevron.bottom")
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 18, height: 18)
                    .foregroundStyle(Theme.colors.secondaryText)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(isExpanded ? Text("Hide") : Text("Show"))
    }

    private func keyRow(_ row: KeyRow) -> some View {
        VStack(alignment: .leading, spacing: Theme.spacing.xs) {
            Text(row.title)
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundStyle(Theme.colors.secondaryText)

            HStack(spacing: 0) {
                Text(row.key)
                    .font(.system(size: 12, weight: .regular, design: .monospaced))
                    .foregroundStyle(Theme.colors.text)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, Theme.spacing.md)

                copyButton(row.key)
            }
            .frame(height: 44)
            .background(
                Theme.colors.background,
                in: RoundedRectangle(cornerRadius: Theme.radius.sm, style: .continuous)
            )
        }
    }

    private func copyButton(_ key: String) -> some View {
        let copied = copiedKey == key
        return Button {
            UIPasteboard.general.string = key
            copiedKey = key
            Task {
                try? await Task.sleep(for: .seconds(1.5))
                if copiedKey == key {
                    copiedKey = nil
                }
            }
        } label: {
            Image(copied ? "checkmark" : "doc.on.doc")
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: 20, height: 20)
                .foregroundStyle(Theme.colors.secondaryText)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(copied ? Text("Copied") : Text("Copy"))
    }

    private struct KeyRow: Identifiable {
        let id: String
        let title: LocalizedStringKey
        let key: String
    }
}
