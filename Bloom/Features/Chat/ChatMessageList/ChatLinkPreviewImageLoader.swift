//
//  ChatLinkPreviewImageLoader.swift
//  Bloom
//

import BloomCore
import UIKit

/// Caches decoded link-preview images and deduplicates concurrent loads for the same attachment.
@MainActor
enum ChatLinkPreviewImageLoader {
    private static let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 100
        return cache
    }()

    private static var inFlight: [String: Task<UIImage?, Never>] = [:]

    static func cached(_ id: String) -> UIImage? {
        cache.object(forKey: id as NSString)
    }

    static func image(
        for attachment: MediaAttachment,
        loader: @escaping (MediaAttachment) async -> UIImage?
    ) async -> UIImage? {
        if let cached = cached(attachment.id) {
            return cached
        }
        if let task = inFlight[attachment.id] {
            return await task.value
        }
        let task = Task { await loader(attachment) }
        inFlight[attachment.id] = task
        let image = await task.value
        if let image {
            cache.setObject(image, forKey: attachment.id as NSString)
        }
        inFlight[attachment.id] = nil
        return image
    }

    static func load(attachment: MediaAttachment, manager: BloomManager?) async -> UIImage? {
        guard let manager, let result = await manager.downloadMedia(attachment) else { return nil }
        let path = result.path
        let task: Task<CGImage?, Never> = Task.detached(priority: .userInitiated) {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: path)) else { return nil }
            return AvatarImageDecoder.decode(data, maxPixelSize: 512)
        }
        guard let cgImage = await task.value else { return nil }
        return UIImage(cgImage: cgImage)
    }
}
