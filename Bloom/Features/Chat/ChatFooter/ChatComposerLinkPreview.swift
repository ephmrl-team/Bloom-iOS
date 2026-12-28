//
//  ChatComposerLinkPreview.swift
//  Bloom
//

import BloomCore
import SkulletX
import SwiftUI
import UIKit

/// The link preview inside the composer input, with a Skullet-X skeleton while loading.
struct ChatComposerLinkPreview: View {
    let preview: LinkPreview?
    let isLoading: Bool

    @Environment(\.openURL) private var openURL
    @Environment(BloomManager.self) private var bloomManager
    @State private var image: UIImage?
    @State private var loadedImageID: String?
    @State private var textHeight: CGFloat = 0

    private static let titleLineHeight = UIFont.systemFont(ofSize: 14, weight: .semibold).lineHeight
    private static let descriptionLineHeight = UIFont.systemFont(ofSize: 13, weight: .regular).lineHeight
    private static let defaultSide = titleLineHeight + descriptionLineHeight + Theme.spacing.xxs
    private static let barStyle = SkeletonStyle.bloom(radius: 6)
    private static let thumbnailStyle = SkeletonStyle.bloom(
        radius: Theme.radius.composerInner - Theme.spacing.sm
    )

    private var previewSide: CGFloat {
        textHeight > 0 ? textHeight : Self.defaultSide
    }

    private var isImageLoading: Bool {
        guard let attachment = preview?.image else { return false }
        return image == nil && loadedImageID != attachment.id
    }

    var body: some View {
        card
            .background(
                Theme.colors.foregroundTransparent,
                in: RoundedRectangle(cornerRadius: Theme.radius.composerInner, style: .continuous)
            )
            .clipShape(
                RoundedRectangle(cornerRadius: Theme.radius.composerInner, style: .continuous)
            )
            .task(id: preview?.image?.id) {
                await loadImage()
            }
            .allowsHitTesting(preview != nil && !isLoading)
    }

    private var card: some View {
        content
            .skulletReveal(isLoading: isLoading, style: Self.barStyle) {
                skeleton
            }
    }

    @ViewBuilder
    private var content: some View {
        if let preview {
            button(preview)
        } else {
            skeleton
        }
    }

    private func button(_ preview: LinkPreview) -> some View {
        Button {
            open(preview)
        } label: {
            HStack(alignment: .center, spacing: Theme.spacing.md) {
                if preview.image != nil {
                    thumbnail(preview)
                }
                metadata(preview)
            }
            .padding(Theme.spacing.sm)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(
                RoundedRectangle(cornerRadius: Theme.radius.composerInner, style: .continuous)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityText(preview))
        .accessibilityAddTraits(.isLink)
        .accessibilityIdentifier("chatLinkPreview")
    }

    private func metadata(_ preview: LinkPreview) -> some View {
        VStack(alignment: .leading, spacing: Theme.spacing.xxs) {
            if let title = nonEmpty(preview.title) ?? nonEmpty(preview.siteName) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(Theme.colors.text)
                    .lineLimit(1)
            }
            if let description = nonEmpty(preview.description) {
                Text(description)
                    .font(.system(size: 13, weight: .regular, design: .rounded))
                    .foregroundStyle(Theme.colors.secondaryText)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
            textHeight = height
        }
    }

    private func thumbnail(_ preview: LinkPreview) -> some View {
        ZStack {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else if isImageLoading {
                SkeletonBar(
                    width: previewSide,
                    height: previewSide,
                    style: Self.thumbnailStyle
                )
            } else {
                Theme.colors.foregroundTransparent
            }
        }
        .frame(width: previewSide, height: previewSide)
        .clipShape(
            RoundedRectangle(
                cornerRadius: Theme.radius.composerInner - Theme.spacing.sm,
                style: .continuous
            )
        )
    }

    private var skeleton: some View {
        HStack(alignment: .center, spacing: Theme.spacing.md) {
            SkeletonBar(
                width: previewSide,
                height: previewSide,
                style: Self.thumbnailStyle
            )
            VStack(alignment: .leading, spacing: Theme.spacing.xxs) {
                SkeletonBar(height: Self.titleLineHeight, style: Self.barStyle)
                    .frame(maxWidth: 160, alignment: .leading)
                SkeletonBar(height: Self.descriptionLineHeight, style: Self.barStyle)
                    .frame(maxWidth: 220, alignment: .leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(Theme.spacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityHidden(true)
    }

    private func accessibilityText(_ preview: LinkPreview) -> String {
        nonEmpty(preview.title) ?? nonEmpty(preview.siteName) ?? preview.url
    }

    private func open(_ preview: LinkPreview) {
        guard let url = URL(string: preview.url),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https"
        else { return }
        openURL(url)
    }

    private func loadImage() async {
        guard let attachment = preview?.image else {
            image = nil
            loadedImageID = nil
            return
        }
        if let cached = ChatLinkPreviewImageLoader.cached(attachment.id) {
            image = cached
            loadedImageID = attachment.id
            return
        }
        image = nil
        loadedImageID = nil
        let manager = bloomManager
        let loaded = await ChatLinkPreviewImageLoader.image(for: attachment) { attachment in
            await ChatLinkPreviewImageLoader.load(attachment: attachment, manager: manager)
        }
        guard !Task.isCancelled else { return }
        image = loaded
        loadedImageID = attachment.id
    }

    private func nonEmpty(_ value: String?) -> String? {
        let trimmed = (value ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
