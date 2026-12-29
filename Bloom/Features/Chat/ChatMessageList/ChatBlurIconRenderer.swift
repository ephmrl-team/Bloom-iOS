//
//  ChatBlurIconRenderer.swift
//  Bloom
//

import CoreImage
import CoreImage.CIFilterBuiltins
import UIKit

/// Pre-renders sharp and progressively blurred template levels of an icon for UIKit blur transitions.
enum ChatBlurIconRenderer {
    nonisolated static let blurRadius: CGFloat = 7
    nonisolated static let levelCount = 8
    nonisolated static let margin: CGFloat = blurRadius * 3
    private nonisolated static let ciContext = CIContext()
    private static var cache: [String: [UIImage]] = [:]
    private static var pending: Set<String> = []

    static func levels(for name: String) -> [UIImage]? {
        cache[name]
    }

    static func preload(_ names: [String]) {
        let scale = max(2, UITraitCollection.current.displayScale)
        for name in names where cache[name] == nil && !pending.contains(name) {
            guard let source = UIImage(named: name) else { continue }
            pending.insert(name)
            let base = makeBaseImage(source, scale: scale)
            Task.detached(priority: .userInitiated) {
                let images = Self.renderLevels(from: base, scale: scale)
                await MainActor.run {
                    cache[name] = images
                    pending.remove(name)
                }
            }
        }
    }

    private static func makeBaseImage(_ source: UIImage, scale: CGFloat) -> UIImage {
        let iconSize = source.size
        let canvas = CGSize(
            width: iconSize.width + margin * 2,
            height: iconSize.height + margin * 2
        )
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: canvas, format: format)
        return renderer.image { _ in
            source.withTintColor(.black, renderingMode: .alwaysOriginal)
                .draw(in: CGRect(x: margin, y: margin, width: iconSize.width, height: iconSize.height))
        }
    }

    private nonisolated static func renderLevels(from base: UIImage, scale: CGFloat) -> [UIImage] {
        guard let input = CIImage(image: base) else { return [] }
        let extent = input.extent
        var images: [UIImage] = []
        for level in 0 ..< levelCount {
            let output: CIImage
            if level == 0 {
                output = input
            } else {
                let filter = CIFilter.gaussianBlur()
                filter.inputImage = input.clampedToExtent()
                filter.radius = Float(blurRadius * CGFloat(level) / CGFloat(levelCount - 1) * scale)
                guard let blurred = filter.outputImage?.cropped(to: extent) else { continue }
                output = blurred
            }
            guard let cgImage = ciContext.createCGImage(output, from: extent) else { continue }
            images.append(UIImage(cgImage: cgImage, scale: scale, orientation: .up)
                .withRenderingMode(.alwaysTemplate))
        }
        return images
    }
}
