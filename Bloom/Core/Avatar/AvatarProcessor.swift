//
//  AvatarProcessor.swift
//  Bloom
//

import Accelerate
import BloomCore
import CoreGraphics
import Foundation
import ImageIO
import UIKit

nonisolated struct ProcessedAvatar: Sendable {
    let data: Data
    let thumbhash: String
}

/// Turns a picked photo, camera shot or the default blob into a high-quality WebP (up to 1024×1024)
/// plus its ThumbHash. All functions are synchronous and safe to run in a detached task.
nonisolated enum AvatarProcessor {
    private static let maxOutputSide = 1024
    private static let sourceMaxPixelSize = 2048
    private static let thumbhashSize = 100
    private static let quality: Float = 85

    static func process(data: Data) -> ProcessedAvatar? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let pixelWidth = (properties?[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue ?? 0
        let pixelHeight = (properties?[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue ?? 0
        let sourceSize = max(pixelWidth, pixelHeight)
        let maxPixelSize = sourceSize > 0 ? min(sourceSize, sourceMaxPixelSize) : sourceMaxPixelSize
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        guard let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        return process(cgImage: thumbnail)
    }

    static func process(cameraImage: UIImage) -> ProcessedAvatar? {
        guard let cgImage = cameraImage.cgImage else { return nil }
        return process(cgImage: cgImage, orientation: cameraImage.imageOrientation)
    }

    private static func process(cgImage: CGImage) -> ProcessedAvatar? {
        process(cgImage: cgImage, orientation: .up)
    }

    private static func process(cgImage: CGImage, orientation: UIImage.Orientation) -> ProcessedAvatar? {
        let side = min(cgImage.width, cgImage.height)
        let crop = CGRect(
            x: (cgImage.width - side) / 2,
            y: (cgImage.height - side) / 2,
            width: side,
            height: side
        )
        let outputSide = min(side, maxOutputSide)
        guard let square = cgImage.cropping(to: crop),
              let rgba = render(square, size: outputSide, orientation: orientation),
              let webp = AvatarWebP.encode(
                  rgba: rgba,
                  width: outputSide,
                  height: outputSide,
                  quality: quality
              ),
              let thumbRGBA = render(square, size: thumbhashSize, orientation: orientation),
              let hash = ThumbHash.encode(rgba: thumbRGBA, width: thumbhashSize, height: thumbhashSize)
        else {
            return nil
        }
        return ProcessedAvatar(data: webp, thumbhash: hash.base64EncodedString())
    }

    /// Draws a square into a straight-alpha RGBA buffer; drawing also strips all source metadata.
    private static func render(
        _ image: CGImage,
        size: Int,
        orientation: UIImage.Orientation
    ) -> [UInt8]? {
        var rgba = [UInt8](repeating: 0, count: size * size * 4)
        let drawn = rgba.withUnsafeMutableBytes { buffer -> Bool in
            guard let base = buffer.baseAddress,
                  let context = CGContext(
                      data: base,
                      width: size,
                      height: size,
                      bitsPerComponent: 8,
                      bytesPerRow: size * 4,
                      space: CGColorSpaceCreateDeviceRGB(),
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                  )
            else {
                return false
            }
            context.interpolationQuality = .high
            apply(orientation, to: context, size: CGFloat(size))
            context.draw(image, in: CGRect(x: 0, y: 0, width: size, height: size))
            return true
        }
        guard drawn else { return nil }
        return unpremultiply(&rgba, width: size, height: size) ? rgba : nil
    }

    private static func apply(_ orientation: UIImage.Orientation, to context: CGContext, size: CGFloat) {
        var transform = CGAffineTransform.identity
        switch orientation {
        case .down, .downMirrored:
            transform = transform.translatedBy(x: size, y: size).rotated(by: .pi)
        case .left, .leftMirrored:
            transform = transform.translatedBy(x: size, y: 0).rotated(by: .pi / 2)
        case .right, .rightMirrored:
            transform = transform.translatedBy(x: 0, y: size).rotated(by: -.pi / 2)
        case .up, .upMirrored:
            break
        @unknown default:
            break
        }
        switch orientation {
        case .upMirrored, .downMirrored, .leftMirrored, .rightMirrored:
            transform = transform.translatedBy(x: size, y: 0).scaledBy(x: -1, y: 1)
        default:
            break
        }
        context.concatenate(transform)
    }

    private static func unpremultiply(_ rgba: inout [UInt8], width: Int, height: Int) -> Bool {
        rgba.withUnsafeMutableBytes { buffer in
            guard let base = buffer.baseAddress else { return false }
            var source = vImage_Buffer(
                data: base,
                height: vImagePixelCount(height),
                width: vImagePixelCount(width),
                rowBytes: width * 4
            )
            var destination = source
            let flags = vImage_Flags(kvImageNoFlags)
            return vImageUnpremultiplyData_RGBA8888(&source, &destination, flags) == kvImageNoError
        }
    }
}
