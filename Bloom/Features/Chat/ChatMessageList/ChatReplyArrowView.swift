//
//  ChatReplyArrowView.swift
//  Bloom
//

import CoreImage
import CoreImage.CIFilterBuiltins
import UIKit

/// The reply arrow that fades in and sharpens as the swipe progresses.
final class ChatReplyArrowView: UIView {
    private nonisolated static let ciContext = CIContext()
    /// Room around the icon for the widest blur to fade out before the image edge.
    private static let blurMargin = ChatReplySwipeMetrics.arrowMaxBlurRadius * 3
    private static let canvasSize = ChatReplySwipeMetrics.iconSize + blurMargin * 2
    private static let maxBlurLevel = Int(
        (ChatReplySwipeMetrics.arrowMaxBlurRadius / ChatReplySwipeMetrics.arrowBlurStep).rounded()
    )

    private let sourceImage = UIImage(named: "arrowshape.turn.left")
    private let arrowImage = UIImage(named: "arrowshape.turn.left")?.withRenderingMode(.alwaysTemplate)
    private let imageView = UIImageView()
    private var blurredImages: [Int: UIImage] = [:]
    private var currentLevel = 0
    private var hasRenderedImages = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isUserInteractionEnabled = false
        clipsToBounds = false

        imageView.image = arrowImage
        imageView.contentMode = .scaleAspectFit
        addSubview(imageView)
        prepareImages()
    }

    required init?(coder: NSCoder) {
        nil
    }

    func setTint(_ color: UIColor) {
        imageView.tintColor = color
    }

    func apply(progress: CGFloat) {
        let clamped = min(1, max(0, progress))
        alpha = clamped
        let scale = 0.6 + 0.4 * clamped
        transform = CGAffineTransform(scaleX: scale, y: scale)
        let radius = ChatReplySwipeMetrics.arrowBlurRadius(progress: clamped)
        currentLevel = Int((radius / ChatReplySwipeMetrics.arrowBlurStep).rounded())
        imageView.image = image(for: currentLevel)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        imageView.frame = hasRenderedImages
            ? bounds.insetBy(dx: -Self.blurMargin, dy: -Self.blurMargin)
            : bounds
    }

    private func prepareImages() {
        guard let sourceImage else { return }
        let scale = max(2, UITraitCollection.current.displayScale)
        let base = makeBaseImage(from: sourceImage, scale: scale)
        let maxLevel = Self.maxBlurLevel
        let blurStep = ChatReplySwipeMetrics.arrowBlurStep
        Task { [weak self] in
            let images = await Task.detached(priority: .userInitiated) {
                Self.renderLevels(from: base, scale: scale, maxLevel: maxLevel, blurStep: blurStep)
            }.value
            guard let self, !Task.isCancelled, !images.isEmpty else { return }
            self.applyRenderedImages(images)
        }
    }

    private func makeBaseImage(from sourceImage: UIImage, scale: CGFloat) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = false
        let size = Self.canvasSize
        let iconSize = ChatReplySwipeMetrics.iconSize
        let iconRect = CGRect(
            x: (size - iconSize) / 2,
            y: (size - iconSize) / 2,
            width: iconSize,
            height: iconSize
        )
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size), format: format)
        return renderer.image { _ in
            sourceImage.withTintColor(.black, renderingMode: .alwaysOriginal).draw(in: iconRect)
        }
    }

    private func applyRenderedImages(_ images: [Int: UIImage]) {
        blurredImages = images
        hasRenderedImages = true
        imageView.image = image(for: currentLevel)
        setNeedsLayout()
        layoutIfNeeded()
    }

    /// Blurs every level once off the main thread; the canvas already has room for the halo.
    private nonisolated static func renderLevels(
        from source: UIImage,
        scale: CGFloat,
        maxLevel: Int,
        blurStep: CGFloat
    ) -> [Int: UIImage] {
        guard let input = CIImage(image: source) else { return [:] }
        let extent = input.extent
        var images: [Int: UIImage] = [:]
        for level in 0 ... maxLevel {
            let output: CIImage
            if level == 0 {
                output = input
            } else {
                let filter = CIFilter.gaussianBlur()
                filter.inputImage = input.clampedToExtent()
                filter.radius = Float(CGFloat(level) * blurStep * scale)
                guard let blurred = filter.outputImage?.cropped(to: extent) else { continue }
                output = blurred
            }
            guard let cgImage = ciContext.createCGImage(output, from: extent) else { continue }
            images[level] = UIImage(cgImage: cgImage, scale: scale, orientation: .up)
                .withRenderingMode(.alwaysTemplate)
        }
        return images
    }

    private func image(for level: Int) -> UIImage? {
        blurredImages[level] ?? arrowImage
    }
}
