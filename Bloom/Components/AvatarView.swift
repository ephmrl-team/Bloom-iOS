//
//  AvatarView.swift
//  Bloom
//
//  Created by Аскольд on 11.08.2026.
//

import Blobs
import SwiftUI

enum AvatarSize {
    case xs, xsLarge, sm, md, mdLarge, lg, xl, xxl, xxxl, xxxxl

    var dimension: CGFloat {
        switch self {
        case .xs: return 34
        case .xsLarge: return 36
        case .sm: return 40
        case .md: return 44
        case .mdLarge: return 48
        case .lg: return 56
        case .xl: return 76
        case .xxl: return 100
        case .xxxl: return 128
        case .xxxxl: return 160
        }
    }
}

struct AvatarView: View {
    var size: AvatarSize = .md
    var square: Bool = false
    var image: String?
    var thumbhash: String?
    var id: String = ""
    var name: String = ""
    var seed: String = ""
    var animated: Bool = false
    /// Stretches the avatar to the space it is given instead of its fixed `size`.
    var fills: Bool = false

    @Environment(\.displayScale) private var displayScale
    @State private var loadedImage: UIImage?
    @State private var placeholderImage: UIImage?

    private var dimension: CGFloat {
        size.dimension
    }

    private var targetSize: CGFloat {
        fills ? 512 : dimension
    }

    private var loadKey: String {
        "\(image ?? "")|\(thumbhash ?? "")|\(Int(targetSize * displayScale))"
    }

    private var hasRemoteImage: Bool {
        AvatarURLResolver.url(for: image) != nil
    }

    var body: some View {
        Group {
            if let uiImage = loadedImage ?? AvatarImageStore.shared.cached(
                identifier: image,
                targetSize: targetSize,
                scale: 2
            ) {
                Image(uiImage: uiImage)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
            } else if let placeholder = placeholderImage
                ?? AvatarImageStore.shared.cachedPlaceholder(for: thumbhash)
            {
                Image(uiImage: placeholder)
                    .resizable()
                    .interpolation(.medium)
                    .scaledToFill()
            } else if hasRemoteImage {
                Theme.colors.secondaryBackground
            } else {
                defaultAvatarView
            }
        }
        .frame(width: fills ? nil : dimension, height: fills ? nil : dimension)
        .frame(maxWidth: fills ? .infinity : nil, maxHeight: fills ? .infinity : nil)
        .clipShape(square ? AnyShape(Rectangle()) : AnyShape(Circle()))
        .task(id: loadKey) {
            await load()
        }
    }

    private func load() async {
        loadedImage = nil
        placeholderImage = nil
        if let cached = AvatarImageStore.shared.cached(
            identifier: image,
            targetSize: targetSize,
            scale: displayScale
        ) {
            loadedImage = cached
            return
        }
        async let placeholderTask = AvatarImageStore.shared.placeholder(for: thumbhash)
        async let imageTask = AvatarImageStore.shared.load(
            identifier: image,
            targetSize: targetSize,
            scale: displayScale
        )
        if let placeholder = await placeholderTask, !Task.isCancelled {
            placeholderImage = placeholder
        }
        if let loaded = await imageTask, !Task.isCancelled {
            loadedImage = loaded
        }
    }

    private var defaultAvatarView: some View {
        BlobAvatar(
            seed: seed.isEmpty ? id : seed,
            size: fills ? nil : dimension,
            container: square ? .rectangle : .circle,
            animated: animated
        )
    }
}
