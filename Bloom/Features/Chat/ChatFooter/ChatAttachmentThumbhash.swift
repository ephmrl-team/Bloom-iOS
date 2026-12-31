//
//  ChatAttachmentThumbhash.swift
//  Bloom
//

import Accelerate
import BloomCore
import CoreGraphics
import UIKit

/// Builds a compact ThumbHash placeholder for a chat photo or video frame.
nonisolated enum ChatAttachmentThumbhash {
    private static let maxSide = 100

    private struct Dimensions {
        let width: Int
        let height: Int
        let drawWidth: Int
        let drawHeight: Int
    }

    static func make(cgImage: CGImage, orientation: UIImage.Orientation = .up) -> String? {
        guard let dimensions = dimensions(for: cgImage, orientation: orientation),
              var rgba = render(cgImage, orientation: orientation, dimensions: dimensions),
              let clean = unpremultiply(
                  &rgba,
                  width: dimensions.width,
                  height: dimensions.height
              ),
              let hash = ThumbHash.encode(
                  rgba: clean,
                  width: dimensions.width,
                  height: dimensions.height
              )
        else { return nil }
        return hash.base64EncodedString()
    }

    private static func dimensions(
        for cgImage: CGImage,
        orientation: UIImage.Orientation
    ) -> Dimensions? {
        let sourceWidth = cgImage.width
        let sourceHeight = cgImage.height
        guard sourceWidth > 0, sourceHeight > 0 else { return nil }
        let scale = min(1, CGFloat(maxSide) / CGFloat(max(sourceWidth, sourceHeight)))
        let drawWidth = max(1, Int((CGFloat(sourceWidth) * scale).rounded()))
        let drawHeight = max(1, Int((CGFloat(sourceHeight) * scale).rounded()))
        let swapsAxes = orientation == .left || orientation == .leftMirrored
            || orientation == .right || orientation == .rightMirrored
        return Dimensions(
            width: swapsAxes ? drawHeight : drawWidth,
            height: swapsAxes ? drawWidth : drawHeight,
            drawWidth: drawWidth,
            drawHeight: drawHeight
        )
    }

    private static func render(
        _ cgImage: CGImage,
        orientation: UIImage.Orientation,
        dimensions: Dimensions
    ) -> [UInt8]? {
        let width = dimensions.width
        let height = dimensions.height
        var rgba = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = rgba.withUnsafeMutableBytes { buffer -> Bool in
            guard let base = buffer.baseAddress,
                  let context = makeContext(base: base, dimensions: dimensions)
            else { return false }
            context.interpolationQuality = .high
            apply(orientation, to: context, width: CGFloat(width), height: CGFloat(height))
            context.draw(cgImage, in: CGRect(
                x: 0,
                y: 0,
                width: dimensions.drawWidth,
                height: dimensions.drawHeight
            ))
            return true
        }
        return drawn ? rgba : nil
    }

    private static func makeContext(
        base: UnsafeMutableRawPointer,
        dimensions: Dimensions
    ) -> CGContext? {
        CGContext(
            data: base,
            width: dimensions.width,
            height: dimensions.height,
            bitsPerComponent: 8,
            bytesPerRow: dimensions.width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
    }

    private static func apply(
        _ orientation: UIImage.Orientation,
        to context: CGContext,
        width: CGFloat,
        height: CGFloat
    ) {
        var transform = CGAffineTransform.identity
        switch orientation {
        case .down, .downMirrored:
            transform = transform.translatedBy(x: width, y: height).rotated(by: .pi)
        case .left, .leftMirrored:
            transform = transform.translatedBy(x: width, y: 0).rotated(by: .pi / 2)
        case .right, .rightMirrored:
            transform = transform.translatedBy(x: 0, y: height).rotated(by: -.pi / 2)
        case .up, .upMirrored:
            break
        @unknown default:
            break
        }
        switch orientation {
        case .upMirrored, .downMirrored, .leftMirrored, .rightMirrored:
            transform = transform.translatedBy(x: width, y: 0).scaledBy(x: -1, y: 1)
        default:
            break
        }
        context.concatenate(transform)
    }

    private static func unpremultiply(_ rgba: inout [UInt8], width: Int, height: Int) -> [UInt8]? {
        let valid = rgba.withUnsafeMutableBytes { buffer -> Bool in
            guard let base = buffer.baseAddress else { return false }
            var source = vImage_Buffer(
                data: base,
                height: vImagePixelCount(height),
                width: vImagePixelCount(width),
                rowBytes: width * 4
            )
            var destination = source
            return vImageUnpremultiplyData_RGBA8888(
                &source,
                &destination,
                vImage_Flags(kvImageNoFlags)
            ) == kvImageNoError
        }
        return valid ? rgba : nil
    }
}
