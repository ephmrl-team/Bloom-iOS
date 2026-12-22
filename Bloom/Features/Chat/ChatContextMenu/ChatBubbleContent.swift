//
//  ChatBubbleContent.swift
//  Bloom
//

import BloomCore
import SwiftUI

/// The message bubble used by the chat-list and appearance previews.
struct ChatBubbleContent: View {
    let item: MessageItem
    var accentOverride: AppAccent?

    @AppStorage(AppAccent.storageKey) private var accentRaw = AppAccent.blue.rawValue

    private var accent: AppAccent {
        accentOverride ?? AppAccent(rawValue: accentRaw) ?? .blue
    }

    private enum Layout {
        static let bubbleCornerRadius: CGFloat = 24
        static let emojiOverlayCornerRadius: CGFloat = 20
        static let minBubbleWidth: CGFloat = 60
        static let minBubbleHeight: CGFloat = 40
        static let previewMinWidth: CGFloat = 240
        static let previewImageHeight: CGFloat = 160
    }

    private var textColor: Color {
        item.me ? accent.contentColor : Theme.colors.text
    }

    private var backgroundColor: Color {
        item.me ? accent.color : Theme.colors.secondaryBackground
    }

    private var previewBackground: Color {
        item.me
            ? Theme.colors.shiftedPreviewBackground(from: accent.color, accent: accent)
            : Theme.colors.linkPreviewBackground
    }

    private var previewTitleColor: Color {
        item.me ? accent.contentColor : Theme.colors.text
    }

    private var previewSecondaryColor: Color {
        item.me ? accent.contentColor.opacity(0.8) : Theme.colors.secondaryText
    }

    private var hasPreview: Bool {
        guard !item.isOnlyEmojis, let preview = item.preview else { return false }
        return preview.image != nil
            || !(preview.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !(preview.description ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !(preview.siteName ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        if item.isOnlyEmojis {
            emojiBubble
        } else if hasPreview, let preview = item.preview {
            previewBubble(preview)
        } else {
            textBubble
        }
    }

    private var emojiBubble: some View {
        Text(item.content)
            .font(.system(size: item.emojiSize, weight: .regular, design: .rounded))
            .padding(.bottom, item.isSingleEmoji ? 0 : Theme.spacing.xxl)
            .overlay(
                timeBadge(item.date),
                alignment: item.me ? .bottomTrailing : .bottomLeading
            )
    }

    private var textBubble: some View {
        Text("\(item.content)\(invisibleSpaceForTime)")
            .font(.system(size: 17, weight: .regular, design: .rounded))
            .foregroundColor(textColor)
            .padding(.horizontal, 15)
            .padding(.vertical, 11)
            .frame(minWidth: Layout.minBubbleWidth, minHeight: Layout.minBubbleHeight, alignment: .leading)
            .background(backgroundColor, in: BubbleShape(cornerRadius: Layout.bubbleCornerRadius))
            .overlay(
                Text(item.date)
                    .font(.system(size: 12, weight: .regular, design: .rounded))
                    .foregroundColor(textColor.opacity(0.5))
                    .padding(.trailing, 13)
                    .padding(.bottom, 9),
                alignment: .bottomTrailing
            )
    }

    private func previewBubble(_ preview: LinkPreview) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(item.content)
                .font(.system(size: 17, weight: .regular, design: .rounded))
                .foregroundColor(textColor)
                .padding(.horizontal, 15)
                .padding(.top, 11)
            previewCard(preview)
                .padding(.horizontal, 4)
                .padding(.bottom, 4)
        }
        .frame(minWidth: Layout.previewMinWidth, alignment: .leading)
        .background(backgroundColor, in: BubbleShape(cornerRadius: Layout.bubbleCornerRadius))
    }

    private func previewCard(_ preview: LinkPreview) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            previewMetadata(preview)
                .padding(.horizontal, 12)
                .padding(.top, 10)
                .padding(.bottom, preview.image == nil ? 10 : 8)
            if preview.image != nil {
                RoundedRectangle(cornerRadius: ChatBubbleLayout.previewCornerRadius)
                    .fill(Theme.colors.foregroundTransparent)
                    .frame(maxWidth: .infinity)
                    .frame(height: Layout.previewImageHeight)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            previewBackground,
            in: RoundedRectangle(cornerRadius: ChatBubbleLayout.previewCornerRadius)
        )
        .clipShape(RoundedRectangle(cornerRadius: ChatBubbleLayout.previewCornerRadius))
        .overlay(
            timeBadge(item.date)
                .padding(.trailing, 10)
                .padding(.bottom, 10),
            alignment: .bottomTrailing
        )
    }

    private func previewMetadata(_ preview: LinkPreview) -> some View {
        let hasTitle = nonEmpty(preview.title) != nil
        let hasDescription = nonEmpty(preview.description) != nil
        return VStack(alignment: .leading, spacing: 0) {
            if let title = nonEmpty(preview.title) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundColor(previewTitleColor)
                    .lineLimit(2)
            }
            if let description = nonEmpty(preview.description) {
                Text(description)
                    .font(.system(size: 13, weight: .regular, design: .rounded))
                    .foregroundColor(previewSecondaryColor)
                    .lineLimit(2)
                    .padding(.top, hasTitle ? 4 : 0)
            }
            if let site = nonEmpty(preview.siteName) {
                Text(site)
                    .font(.system(size: 12, weight: .regular, design: .rounded))
                    .foregroundColor(previewSecondaryColor)
                    .lineLimit(1)
                    .padding(.top, hasTitle || hasDescription ? 8 : 0)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func timeBadge(_ date: String) -> some View {
        Text(date)
            .font(.system(size: 12, weight: .regular, design: .rounded))
            .foregroundColor(Theme.colors.text)
            .padding(.vertical, 5)
            .padding(.horizontal, 10)
            .background(
                .thinMaterial,
                in: Capsule()
            )
    }

    private func nonEmpty(_ value: String?) -> String? {
        let trimmed = (value ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// Reserves the timestamp width so the bubble does not grow when the time appears.
    private var invisibleSpaceForTime: Text {
        Text("\u{00A0}\u{00A0}" + item.date)
            .font(.system(size: 12, weight: .regular, design: .rounded))
            .foregroundColor(.clear)
    }
}

private struct BubbleShape: Shape {
    let cornerRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        let radius = min(cornerRadius, min(rect.width, rect.height) / 2)
        return RoundedRectangle(cornerRadius: radius, style: .continuous).path(in: rect)
    }
}
