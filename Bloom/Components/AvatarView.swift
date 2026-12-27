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
    var localImage: UIImage? = .none
    var blobHost: BlobAvatarHost?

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

    private var loadedOrLocalImage: UIImage? {
        if let localImage {
            return localImage
        }
        return loadedImage ?? AvatarImageStore.shared.cached(
            identifier: image,
            targetSize: targetSize,
            scale: displayScale
        )
    }

    private var placeholder: UIImage? {
        placeholderImage ?? AvatarImageStore.shared.cachedPlaceholder(for: thumbhash)
    }

    private var contentKey: String {
        let localID = localImage.map { String(ObjectIdentifier($0).hashValue) } ?? ""
        let loadedID = loadedImage.map { String(ObjectIdentifier($0).hashValue) } ?? ""
        let placeholderID = placeholderImage.map { String(ObjectIdentifier($0).hashValue) } ?? ""
        return "\(localID)|\(loadedID)|\(placeholderID)|\(image ?? "")|\(thumbhash ?? "")"
    }

    var body: some View {
        ZStack {
            if let placeholder {
                Image(uiImage: placeholder)
                    .resizable()
                    .interpolation(.medium)
                    .scaledToFill()
                    .transition(.opacity)
            }
            if let uiImage = loadedOrLocalImage {
                Image(uiImage: uiImage)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
                    .transition(.opacity)
            } else if placeholder == nil {
                if hasRemoteImage {
                    Theme.colors.secondaryBackground
                        .transition(.opacity)
                } else {
                    defaultAvatarView
                        .transition(.opacity)
                }
            }
        }
        .animation(.easeInOut(duration: 0.25), value: contentKey)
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

    @ViewBuilder
    private var defaultAvatarView: some View {
        if animated, let blobHost {
            BlobAvatarHost.HostedView(host: blobHost)
        } else {
            BlobAvatar(
                seed: seed.isEmpty ? id : seed,
                size: fills ? nil : dimension,
                container: square ? .rectangle : .circle,
                animated: animated
            )
        }
    }
}
