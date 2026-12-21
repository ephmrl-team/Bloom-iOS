//
//  AvatarImageDecoder.swift
//  Bloom
//

import CoreGraphics
import Foundation
import ImageIO

/// Decodes avatar bytes from any image format the backend accepts (WebP, JPEG, PNG, HEIC, AVIF).
nonisolated enum AvatarImageDecoder {
    static func decode(_ data: Data, maxPixelSize: Int) -> CGImage? {
        if AvatarWebP.isWebP(data), let image = AvatarWebP.decode(data, maxPixelSize: maxPixelSize) {
            return image
        }
        return decodeWithImageIO(data, maxPixelSize: maxPixelSize)
    }

    private static func decodeWithImageIO(_ data: Data, maxPixelSize: Int) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: max(maxPixelSize, 1),
            kCGImageSourceShouldCacheImmediately: true,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}
