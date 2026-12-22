//
//  AvatarWebP.swift
//  Bloom
//

import Accelerate
import CoreGraphics
import Foundation
import libwebp

/// WebP-only avatar codec. Every entry point is synchronous and nonisolated so callers can
/// run it inside a detached task without touching the main actor.
nonisolated enum AvatarWebP {
    static func isWebP(_ data: Data) -> Bool {
        guard data.count >= 12 else { return false }
        let header = Array(data.prefix(12))
        return header.starts(with: [0x52, 0x49, 0x46, 0x46])
            && header[8 ... 11].elementsEqual([0x57, 0x45, 0x42, 0x50])
    }

    /// `quality` uses libwebp's 0...100 scale.
    static func encode(rgba: [UInt8], width: Int, height: Int, quality: Float) -> Data? {
        guard width > 0, height > 0, rgba.count >= width * height * 4 else { return nil }
        var output: UnsafeMutablePointer<UInt8>?
        let size = rgba.withUnsafeBytes { buffer -> Int in
            guard let base = buffer.bindMemory(to: UInt8.self).baseAddress else { return 0 }
            return WebPEncodeRGBA(base, Int32(width), Int32(height), Int32(width * 4), quality, &output)
        }
        guard size > 0, let output else { return nil }
        defer { WebPFree(output) }
        return Data(bytes: output, count: size)
    }

    /// Decodes WebP bytes and downsamples to fit `maxPixelSize` when it is smaller than the source.
    static func decode(_ data: Data, maxPixelSize: Int) -> CGImage? {
        var width: Int32 = 0
        var height: Int32 = 0
        let decoded: UnsafeMutablePointer<UInt8>? = data.withUnsafeBytes { buffer in
            guard let base = buffer.bindMemory(to: UInt8.self).baseAddress, WebPGetInfo(
                base,
                data.count,
                &width,
                &height
            ) != 0 else { return nil }
            return WebPDecodeRGBA(base, data.count, &width, &height)
        }
        guard let decoded, width > 0, height > 0 else { return nil }
        defer { WebPFree(decoded) }

        let byteCount = Int(width) * Int(height) * 4
        var rgba = [UInt8](repeating: 0, count: byteCount)
        rgba.withUnsafeMutableBytes { destination in
            destination.copyMemory(from: UnsafeRawBufferPointer(start: decoded, count: byteCount))
        }
        guard premultiply(&rgba, width: Int(width), height: Int(height)),
              let source = makeImage(rgba: rgba, width: Int(width), height: Int(height))
        else { return nil }
        return downsampled(source, maxPixelSize: maxPixelSize) ?? source
    }

    private static func makeImage(rgba: [UInt8], width: Int, height: Int) -> CGImage? {
        guard let provider = CGDataProvider(data: Data(rgba) as CFData) else { return nil }
        return CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: true,
            intent: .defaultIntent
        )
    }

    private static func downsampled(_ image: CGImage, maxPixelSize: Int) -> CGImage? {
        let longest = max(image.width, image.height)
        guard maxPixelSize > 0, longest > maxPixelSize else { return nil }
        let scale = CGFloat(maxPixelSize) / CGFloat(longest)
        let width = max(1, Int((CGFloat(image.width) * scale).rounded()))
        let height = max(1, Int((CGFloat(image.height) * scale).rounded()))
        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage()
    }

    /// WebPDecodeRGBA returns straight alpha; CGImage expects premultiplied pixels.
    private static func premultiply(_ rgba: inout [UInt8], width: Int, height: Int) -> Bool {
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
            return vImagePremultiplyData_RGBA8888(&source, &destination, flags) == kvImageNoError
        }
    }
}
