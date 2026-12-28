//
//  CloudStorageThumbnailView.swift
//  Bloom
//

import BloomCore
import SwiftUI
import UIKit

/// A cloud file thumbnail: thumbhash placeholder, then the downloaded photo for images.
struct CloudStorageThumbnailView: View {
    let attachment: MediaAttachment?

    @Environment(BloomManager.self) private var bloomManager
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                SettingsIconBadge(icon: CloudStorageFileRow.iconName(for: attachment), tint: .blue)
            }
        }
        .frame(width: SettingsLayout.badgeSize, height: SettingsLayout.badgeSize)
        .clipShape(RoundedRectangle(cornerRadius: SettingsLayout.badgeRadius, style: .continuous))
        .accessibilityHidden(true)
        .task(id: attachment?.id) {
            await loadImage()
        }
    }

    private func loadImage() async {
        image = nil
        guard let attachment else { return }
        if attachment.kind == "image", let cached = ChatLinkPreviewImageLoader.cached(attachment.id) {
            image = cached
            return
        }
        await loadThumbhash(for: attachment)
        guard !Task.isCancelled, attachment.kind == "image" else { return }
        let loaded = await ChatLinkPreviewImageLoader.image(for: attachment) { attachment in
            await ChatLinkPreviewImageLoader.load(attachment: attachment, manager: bloomManager)
        }
        guard !Task.isCancelled else { return }
        if let loaded {
            image = loaded
        }
    }

    private func loadThumbhash(for attachment: MediaAttachment) async {
        guard let thumbhash = attachment.thumbhash, !thumbhash.isEmpty else { return }
        if let cached = AvatarImageStore.shared.cachedPlaceholder(for: thumbhash) {
            image = cached
            return
        }
        let placeholder = await AvatarImageStore.shared.placeholder(for: thumbhash)
        guard !Task.isCancelled else { return }
        if let placeholder {
            image = placeholder
        }
    }
}
