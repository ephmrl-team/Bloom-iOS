//
//  ChatReplyArrowView.swift
//  Bloom
//

import CoreImage
import CoreImage.CIFilterBuiltins
import UIKit

/// The reply arrow that fades in and sharpens as the swipe progresses.
final class ChatReplyArrowView: UIView {
    private static let ciContext = CIContext()

    private let sourceImage = UIImage(named: "arrowshape.turn.left")
    private let arrowImage = UIImage(named: "arrowshape.turn.left")?.withRenderingMode(.alwaysTemplate)
    private let imageView = UIImageView()
    private var blurredImages: [Int: UIImage] = [:]

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isUserInteractionEnabled = false
        clipsToBounds = false

        imageView.image = arrowImage
        imageView.contentMode = .scaleAspectFit
        addSubview(imageView)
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
        imageView.image = image(for: ChatReplySwipeMetrics.arrowBlurRadius(progress: clamped))
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        imageView.frame = bounds
    }

    private func image(for radius: CGFloat) -> UIImage? {
        let level = Int((radius / ChatReplySwipeMetrics.arrowBlurStep).rounded())
        guard level > 0 else { return arrowImage }
        if let cached = blurredImages[level] {
            return cached
        }
        guard let sourceImage, let input = CIImage(image: sourceImage) else {
            return arrowImage
        }
        let filter = CIFilter.gaussianBlur()
        filter.inputImage = input.clampedToExtent()
        filter.radius = Float(CGFloat(level) * ChatReplySwipeMetrics.arrowBlurStep)
        guard let output = filter.outputImage?.cropped(to: input.extent),
              let cgImage = Self.ciContext.createCGImage(output, from: input.extent)
        else {
            return arrowImage
        }
        let blurred = UIImage(cgImage: cgImage, scale: sourceImage.scale, orientation: .up)
            .withRenderingMode(.alwaysTemplate)
        blurredImages[level] = blurred
        return blurred
    }
}
