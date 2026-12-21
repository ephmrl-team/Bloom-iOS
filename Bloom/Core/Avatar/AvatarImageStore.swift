//
//  AvatarImageStore.swift
//  Bloom
//

import BloomCore
import CoreGraphics
import CryptoKit
import Foundation
import OSLog
import UIKit

/// Two-level avatar cache: decoded UIImages in memory (cost-limited) and WebP bytes on disk.
/// Network, disk and WebP decoding all run in detached tasks; the main actor only hands out results.
@MainActor
final class AvatarImageStore {
    static let shared = AvatarImageStore()

    private let memory: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 200
        cache.totalCostLimit = 32 * 1024 * 1024
        return cache
    }()

    private let placeholders: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 64
        return cache
    }()

    private var inFlight: [String: Task<UIImage?, Never>] = [:]
    private nonisolated static let buckets = [64, 128, 256, 512]
    private nonisolated static let maxBytes = 5 * 1024 * 1024
    private nonisolated static let session: URLSession = {
        let configuration = URLSessionConfiguration.default
        configuration.urlCache = URLCache(
            memoryCapacity: 16 * 1024 * 1024,
            diskCapacity: 128 * 1024 * 1024,
            diskPath: "AvatarHTTP"
        )
        configuration.requestCachePolicy = .returnCacheDataElseLoad
        configuration.httpMaximumConnectionsPerHost = 8
        configuration.timeoutIntervalForRequest = 15
        return URLSession(configuration: configuration)
    }()

    func cached(identifier: String?, targetSize: CGFloat, scale: CGFloat) -> UIImage? {
        guard let identifier, !identifier.isEmpty else { return nil }
        let cacheKey = AvatarURLResolver.cacheKey(for: identifier)
        let start = Self.bucketIndex(for: targetSize * scale)
        for index in start ..< Self.buckets.count {
            let key = Self.memoryKey(cacheKey, bucket: Self.buckets[index])
            if let image = memory.object(forKey: key as NSString) {
                return image
            }
        }
        return nil
    }

    func load(identifier: String?, targetSize: CGFloat, scale: CGFloat) async -> UIImage? {
        guard let identifier, !identifier.isEmpty else { return nil }
        if let cached = cached(identifier: identifier, targetSize: targetSize, scale: scale) {
            return cached
        }
        let bucket = Self.bucket(for: targetSize * scale)
        let cacheKey = AvatarURLResolver.cacheKey(for: identifier)
        let key = Self.memoryKey(cacheKey, bucket: bucket)
        if let existing = inFlight[key] {
            return await existing.value
        }
        let url = AvatarURLResolver.url(for: identifier)
        let task = Task.detached(priority: .userInitiated) {
            await Self.fetch(cacheKey: cacheKey, url: url, bucket: bucket)
        }
        inFlight[key] = task
        let image = await task.value
        inFlight[key] = nil
        if let image {
            memory.setObject(image, forKey: key as NSString, cost: Self.cost(of: image))
        }
        return image
    }

    func cachedPlaceholder(for thumbhash: String?) -> UIImage? {
        guard let thumbhash, !thumbhash.isEmpty else { return nil }
        return placeholders.object(forKey: thumbhash as NSString)
    }

    func placeholder(for thumbhash: String?) async -> UIImage? {
        guard let thumbhash, !thumbhash.isEmpty else { return nil }
        if let cached = placeholders.object(forKey: thumbhash as NSString) {
            return cached
        }
        let image = await Task.detached(priority: .userInitiated) {
            Self.decodeThumbhash(thumbhash)
        }.value
        if let image {
            placeholders.setObject(image, forKey: thumbhash as NSString, cost: Self.cost(of: image))
        }
        return image
    }

    /// Caches freshly uploaded bytes under both the raw backend value and its resolved URL.
    func store(data: Data, identifiers: [String]) async {
        let keys = Set(identifiers.filter { !$0.isEmpty }.map(AvatarURLResolver.cacheKey(for:)))
        guard !keys.isEmpty else { return }
        let stored = await Task.detached(priority: .userInitiated) {
            for key in keys {
                Self.writeDisk(data, cacheKey: key)
            }
            guard let image = AvatarWebP.decode(data, maxPixelSize: 512) else { return [StoredAvatar]() }
            return keys.map { StoredAvatar(key: Self.memoryKey($0, bucket: 512), image: UIImage(cgImage: image)) }
        }.value
        for item in stored {
            memory.setObject(item.image, forKey: item.key as NSString, cost: Self.cost(of: item.image))
        }
    }

    private nonisolated static func fetch(cacheKey: String, url: URL?, bucket: Int) async -> UIImage? {
        if let cachedData = readDisk(cacheKey: cacheKey),
           let image = AvatarWebP.decode(cachedData, maxPixelSize: bucket)
        {
            return UIImage(cgImage: image)
        }
        guard let url else { return nil }
        do {
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200,
                  !data.isEmpty, data.count <= maxBytes, AvatarWebP.isWebP(data)
            else {
                Logger.bloom.error("avatar response rejected")
                return nil
            }
            guard let image = AvatarWebP.decode(data, maxPixelSize: bucket) else {
                Logger.bloom.error("avatar webp decode failed")
                return nil
            }
            writeDisk(data, cacheKey: cacheKey)
            return UIImage(cgImage: image)
        } catch {
            Logger.bloom.error("avatar fetch failed: \(error.localizedDescription, privacy: .private)")
            return nil
        }
    }

    private nonisolated static func decodeThumbhash(_ string: String) -> UIImage? {
        guard let data = decodeBase64(string),
              let decoded = ThumbHash.decode(data, baseSize: 32),
              let provider = CGDataProvider(data: Data(decoded.rgba) as CFData),
              let image = CGImage(
                  width: decoded.width,
                  height: decoded.height,
                  bitsPerComponent: 8,
                  bitsPerPixel: 32,
                  bytesPerRow: decoded.width * 4,
                  space: CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                  provider: provider,
                  decode: nil,
                  shouldInterpolate: true,
                  intent: .defaultIntent
              )
        else {
            return nil
        }
        return UIImage(cgImage: image)
    }

    private nonisolated static func decodeBase64(_ string: String) -> Data? {
        var value = string.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let remainder = value.count % 4
        if remainder > 0 {
            value += String(repeating: "=", count: 4 - remainder)
        }
        return Data(base64Encoded: value, options: .ignoreUnknownCharacters)
    }

    private nonisolated static func bucketIndex(for pixelSize: CGFloat) -> Int {
        buckets.firstIndex { CGFloat($0) >= pixelSize } ?? buckets.count - 1
    }

    private nonisolated static func bucket(for pixelSize: CGFloat) -> Int {
        buckets[bucketIndex(for: pixelSize)]
    }

    private nonisolated static func memoryKey(_ cacheKey: String, bucket: Int) -> String {
        "\(cacheKey)#\(bucket)"
    }

    private nonisolated static func cost(of image: UIImage) -> Int {
        guard let cgImage = image.cgImage else { return 0 }
        return cgImage.width * cgImage.height * 4
    }

    private nonisolated static func diskURL(for cacheKey: String) -> URL {
        let digest = SHA256.hash(data: Data(cacheKey.utf8))
        let name = digest.map { String(format: "%02x", $0) }.joined()
        let root = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        return root.appendingPathComponent("Avatars", isDirectory: true).appendingPathComponent(name)
    }

    private nonisolated static func readDisk(cacheKey: String) -> Data? {
        try? Data(contentsOf: diskURL(for: cacheKey))
    }

    private nonisolated static func writeDisk(_ data: Data, cacheKey: String) {
        let url = diskURL(for: cacheKey)
        do {
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try data.write(to: url, options: .atomic)
        } catch {
            Logger.bloom.error("avatar disk cache write failed: \(error.localizedDescription, privacy: .private)")
        }
    }
}

private nonisolated struct StoredAvatar: @unchecked Sendable {
    let key: String
    let image: UIImage
}
