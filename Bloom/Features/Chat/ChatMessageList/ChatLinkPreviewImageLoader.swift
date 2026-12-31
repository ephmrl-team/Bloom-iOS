//
//  ChatLinkPreviewImageLoader.swift
//  Bloom
//

import BloomCore
import CryptoKit
import UIKit

/// Caches decoded link-preview images and deduplicates concurrent loads for the same attachment.
@MainActor
enum ChatLinkPreviewImageLoader {
    private static let maxCost = 32 * 1024 * 1024
    private nonisolated static let maxPixelSize = 768
    private static let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 100
        cache.totalCostLimit = maxCost
        return cache
    }()

    private static var inFlight: [String: Task<UIImage?, Never>] = [:]

    static func cached(_ id: String) -> UIImage? {
        cache.object(forKey: id as NSString)
    }

    static func store(_ image: UIImage, for id: String) {
        let cost = Int(image.size.width * image.size.height * image.scale * image.scale * 4)
        cache.setObject(image, forKey: id as NSString, cost: cost)
    }

    static func image(
        for attachment: MediaAttachment,
        loader: @escaping @MainActor (MediaAttachment) async -> UIImage?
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
        inFlight[attachment.id] = nil
        if let image {
            let cost = Int(image.size.width * image.size.height * image.scale * image.scale * 4)
            cache.setObject(image, forKey: attachment.id as NSString, cost: cost)
        }
        return image
    }

    static func load(attachment: MediaAttachment, manager: BloomManager?) async -> UIImage? {
        guard attachment.kind != "video" else { return nil }
        let url = diskURL(for: attachment.id)
        if let cached = await loadFromDisk(url: url) {
            return cached
        }
        guard let manager, let result = await manager.downloadMedia(attachment) else { return nil }
        let path = result.path
        let task: Task<CGImage?, Never> = Task.detached(priority: .userInitiated) {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: path), options: .mappedIfSafe),
                  let image = AvatarImageDecoder.decode(
                      data,
                      maxPixelSize: maxPixelSize
                  ) else { return nil }
            if let url, !FileManager.default.fileExists(atPath: url.path) {
                try? data.write(to: url, options: .atomic)
            }
            return image
        }
        guard let cgImage = await task.value else { return nil }
        return UIImage(cgImage: cgImage)
    }

    private static func loadFromDisk(url: URL?) async -> UIImage? {
        guard let url else { return nil }
        let task: Task<CGImage?, Never> = Task.detached(priority: .userInitiated) {
            guard let data = try? Data(contentsOf: url, options: .mappedIfSafe) else { return nil }
            return AvatarImageDecoder.decode(data, maxPixelSize: maxPixelSize)
        }
        guard let cgImage = await task.value else { return nil }
        return UIImage(cgImage: cgImage)
    }

    private static func diskURL(for id: String) -> URL? {
        guard let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else {
            return nil
        }
        let directory = caches.appendingPathComponent("LinkPreviews", isDirectory: true)
        if !FileManager.default.fileExists(atPath: directory.path) {
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        guard let data = id.data(using: .utf8) else { return nil }
        let digest = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        return directory.appendingPathComponent(digest)
    }
}
