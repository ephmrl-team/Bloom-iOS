//
//  AvatarImageStore+Full.swift
//  Bloom
//

import BloomCore
import Foundation
import OSLog
import UIKit

extension AvatarImageStore {
    /// Full-resolution decode for the preview overlay; the regular avatar cache stops at 512 px.
    func loadFull(identifier: String?) async -> UIImage? {
        guard let identifier, !identifier.isEmpty else { return nil }
        let cacheKey = AvatarURLResolver.cacheKey(for: identifier)
        let url = AvatarURLResolver.url(for: identifier)
        return await Task.detached(priority: .userInitiated) { () -> UIImage? in
            if let data = Self.readDisk(cacheKey: cacheKey),
               let image = AvatarImageDecoder.decode(data, maxPixelSize: 2048)
            {
                return UIImage(cgImage: image)
            }
            guard let url else { return nil }
            do {
                let (data, response) = try await Self.session.data(from: url)
                guard let http = response as? HTTPURLResponse, http.statusCode == 200,
                      !data.isEmpty, data.count <= Self.maxBytes,
                      let image = AvatarImageDecoder.decode(data, maxPixelSize: 2048)
                else {
                    return nil
                }
                Self.writeDisk(data, cacheKey: cacheKey)
                return UIImage(cgImage: image)
            } catch {
                Logger.bloom.error("avatar full fetch failed: \(error.localizedDescription, privacy: .private)")
                return nil
            }
        }.value
    }
}
