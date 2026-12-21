//
//  ChatListAvatarView.swift
//  Bloom
//

import Blobs
import SwiftUI
import UIKit

/// UIKit avatar for chat rows: cached image, thumbhash placeholder, or a rendered blob.
final class ChatListAvatarView: UIView {
    private static let blobCache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 128
        cache.totalCostLimit = 8 * 1024 * 1024
        return cache
    }()

    private let imageView = UIImageView()
    private var loadTask: Task<Void, Never>?
    private var loadKey = ""
    private var generation = 0
    private var hasLoadedImage = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        clipsToBounds = true
        layer.cornerRadius = AvatarSize.lg.dimension / 2
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        addSubview(imageView)
    }

    required init?(coder: NSCoder) {
        nil
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        imageView.frame = bounds
    }

    func configure(image: String?, thumbhash: String?, id: String, seed: String) {
        let scale = max(2, UITraitCollection.current.displayScale)
        let key = "\(image ?? "")|\(thumbhash ?? "")|\(id)|\(seed)|\(Int(AvatarSize.lg.dimension * scale))"
        guard key != loadKey else { return }
        reset()
        loadKey = key
        if let cached = AvatarImageStore.shared.cached(
            identifier: image,
            targetSize: AvatarSize.lg.dimension,
            scale: scale
        ) {
            imageView.image = cached
            hasLoadedImage = true
            backgroundColor = .clear
            return
        }
        showFallback(image: image, thumbhash: thumbhash, seed: seed.isEmpty ? id : seed, scale: scale)
        loadTask = makeLoadTask(image: image, thumbhash: thumbhash, scale: scale)
    }

    private func showFallback(image: String?, thumbhash: String?, seed: String, scale: CGFloat) {
        if let placeholder = AvatarImageStore.shared.cachedPlaceholder(for: thumbhash) {
            imageView.image = placeholder
            backgroundColor = .clear
        } else if AvatarURLResolver.url(for: image) != nil {
            backgroundColor = UIColor(Theme.colors.secondaryBackground)
        } else {
            backgroundColor = .clear
            showBlob(seed: seed, scale: scale, generation: generation)
        }
    }

    private func makeLoadTask(image: String?, thumbhash: String?, scale: CGFloat) -> Task<Void, Never> {
        let generation = generation
        let side = AvatarSize.lg.dimension
        return Task { [weak self] in
            async let placeholderTask = AvatarImageStore.shared.placeholder(for: thumbhash)
            async let imageTask = AvatarImageStore.shared.load(
                identifier: image,
                targetSize: side,
                scale: scale
            )
            if let placeholder = await placeholderTask, !Task.isCancelled,
               let self, self.generation == generation, !self.hasLoadedImage
            {
                self.imageView.image = placeholder
                self.backgroundColor = .clear
            }
            if let loaded = await imageTask, !Task.isCancelled,
               let self, self.generation == generation
            {
                self.imageView.image = loaded
                self.hasLoadedImage = true
                self.backgroundColor = .clear
            }
        }
    }

    func reset() {
        loadTask?.cancel()
        loadTask = nil
        loadKey = ""
        generation += 1
        imageView.image = nil
        backgroundColor = .clear
        hasLoadedImage = false
    }

    static func prefetch(image: String?, thumbhash: String?, id: String, seed: String) {
        let scale = max(2, UITraitCollection.current.displayScale)
        if AvatarImageStore.shared.cached(
            identifier: image,
            targetSize: AvatarSize.lg.dimension,
            scale: scale
        ) != nil {
            return
        }
        if AvatarImageStore.shared.cachedPlaceholder(for: thumbhash) != nil {
            return
        }
        guard AvatarURLResolver.url(for: image) == nil else { return }
        let blobSeed = seed.isEmpty ? id : seed
        let key = blobKey(seed: blobSeed, scale: scale)
        guard blobCache.object(forKey: key) == nil else { return }
        Task {
            _ = await loadBlob(seed: blobSeed, scale: scale)
        }
    }

    private func showBlob(seed: String, scale: CGFloat, generation: Int) {
        let key = Self.blobKey(seed: seed, scale: scale)
        if let cached = Self.blobCache.object(forKey: key) {
            imageView.image = cached
            return
        }
        Task { [weak self] in
            guard let image = await Self.loadBlob(seed: seed, scale: scale), let self, self.generation == generation,
                  self.imageView.image == nil else { return }
            self.imageView.image = image
        }
    }

    private static func blobKey(seed: String, scale: CGFloat) -> NSString {
        "\(seed)|\(Int(AvatarSize.lg.dimension * scale))" as NSString
    }

    private static func loadBlob(seed: String, scale: CGFloat) async -> UIImage? {
        let key = blobKey(seed: seed, scale: scale)
        if let cached = blobCache.object(forKey: key) {
            return cached
        }
        let side = AvatarSize.lg.dimension
        let image = await Task.detached(priority: .utility) {
            Self.renderBlob(seed: seed, side: side, scale: scale)
        }.value
        guard let image else { return nil }
        blobCache.setObject(image, forKey: key)
        return image
    }

    private nonisolated static func renderBlob(seed: String, side: CGFloat, scale: CGFloat) -> UIImage? {
        let config = BlobConfig(container: .circle)
        let spec = BlobSpec(seed: seed, config: config)
        guard let image = BlobRenderer.makeImage(
            spec: spec,
            config: config,
            size: CGSize(width: side, height: side),
            scale: scale,
            gaze: BlobGaze.rest(base: spec.baseGaze),
            includesEyes: true
        ) else {
            return nil
        }
        return UIImage(cgImage: image, scale: scale, orientation: .up)
    }
}
