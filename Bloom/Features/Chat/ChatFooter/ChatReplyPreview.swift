//
//  ChatReplyPreview.swift
//  Bloom
//

import SwiftUI

/// The message the composer will answer, shown above the input or inline inside it.
struct ChatReplyPreview: View {
    let text: String
    let clearGlass: Bool
    let namespace: Namespace.ID
    let onCancel: () -> Void
    var isInline: Bool = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if isInline {
            row
                .background(
                    Theme.colors.foregroundTransparent,
                    in: RoundedRectangle(cornerRadius: Theme.radius.composerInner, style: .continuous)
                )
                .clipShape(
                    RoundedRectangle(cornerRadius: Theme.radius.composerInner, style: .continuous)
                )
        } else {
            row
                .glassEffect(
                    clearGlass ? Glass.clear : Glass.regular,
                    in: RoundedRectangle(cornerRadius: Theme.radius.composer, style: .continuous)
                )
                .glassEffectID("replyPreview", in: namespace)
                .glassEffectTransition(reduceMotion ? .identity : .matchedGeometry)
        }
    }

    private var row: some View {
        HStack(spacing: Theme.spacing.sm) {
            Image("arrow.turn.right")
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: 14, height: 14)
                .foregroundStyle(Theme.colors.secondaryText)
            Text(text)
                .font(.system(size: 14, weight: .regular, design: .rounded))
                .foregroundStyle(Theme.colors.secondaryText)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onCancel) {
                Image("x.mark")
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 20, height: 20)
                    .foregroundStyle(Theme.colors.text)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cancel reply")
            .accessibilityIdentifier("chatCancelReplyButton")
        }
        .padding(.leading, Theme.spacing.lg)
        .padding(.trailing, Theme.spacing.xs)
        .frame(minHeight: 44)
    }
}
