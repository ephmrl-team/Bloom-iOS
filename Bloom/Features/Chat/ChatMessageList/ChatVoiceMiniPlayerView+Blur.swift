//
//  ChatVoiceMiniPlayerView+Blur.swift
//  Bloom
//

import CoreImage
import CoreImage.CIFilterBuiltins
import UIKit

extension ChatVoiceMiniPlayerView {
    private nonisolated static let blurLevelCount = 8
    private nonisolated static let blurMaxRadius: CGFloat = 16
    private nonisolated static let blurContext = CIContext(options: [.cacheIntermediates: true])

    func startBlurHide() -> Bool {
        guard let snapshot = makeSnapshot() else { return false }
        cancelBlurAnimation()
        blurLevels = [snapshot]
        let overlay = UIImageView(image: snapshot)
        overlay.frame = capsuleFrame
        overlay.layer.cornerRadius = Self.height / 2
        overlay.layer.cornerCurve = .continuous
        overlay.clipsToBounds = true
        overlay.isUserInteractionEnabled = false
        addSubview(overlay)
        blurOverlay = overlay
        blurStart = CACurrentMediaTime()
        let link = CADisplayLink(target: self, selector: #selector(handleBlurTick))
        link.add(to: .main, forMode: .common)
        blurLink = link
        startBlurLevels(from: snapshot)
        return true
    }

    private func makeSnapshot() -> UIImage? {
        let frame = capsuleFrame
        guard frame.width > 0, frame.height > 0 else { return nil }
        let renderer = UIGraphicsImageRenderer(bounds: frame)
        return renderer.image { _ in
            self.drawHierarchy(in: frame, afterScreenUpdates: true)
        }
    }

    private func startBlurLevels(from snapshot: UIImage) {
        let start = blurStart
        let stream = Self.blurStream(from: snapshot)
        blurTask = Task { [weak self] in
            for await image in stream {
                guard !Task.isCancelled, let self, self.blurStart == start, self.blurOverlay != nil else {
                    return
                }
                self.blurLevels.append(image)
            }
        }
    }

    private nonisolated static func blurStream(from snapshot: UIImage) -> AsyncStream<UIImage> {
        let scale = snapshot.scale
        return AsyncStream { continuation in
            let task = Task.detached(priority: .userInitiated) {
                guard let input = CIImage(image: snapshot) else {
                    continuation.finish()
                    return
                }
                let extent = input.extent
                for level in 1 ..< blurLevelCount {
                    if Task.isCancelled {
                        break
                    }
                    let eased = CGFloat(level) / CGFloat(blurLevelCount - 1)
                    let filter = CIFilter.gaussianBlur()
                    filter.inputImage = input.clampedToExtent()
                    filter.radius = Float(blurMaxRadius * eased * scale)
                    guard let output = filter.outputImage?.cropped(to: extent),
                          let cgImage = blurContext.createCGImage(output, from: extent)
                    else { break }
                    continuation.yield(UIImage(cgImage: cgImage, scale: scale, orientation: .up))
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    @objc func handleBlurTick() {
        let elapsed = CGFloat(CACurrentMediaTime() - blurStart)
        let progress = min(1, max(0, elapsed / CGFloat(ChatVoiceMotion.duration)))
        let eased = progress * progress * (3 - 2 * progress)
        alpha = 1 - eased
        guard progress < 1 else {
            finishBlurAnimation()
            return
        }
        updateBlurOverlay(eased: eased)
    }

    private func updateBlurOverlay(eased: CGFloat) {
        guard !blurLevels.isEmpty else { return }
        let target = Int((eased * CGFloat(Self.blurLevelCount - 1)).rounded())
        let image = blurLevels[min(blurLevels.count - 1, max(0, target))]
        if blurOverlay?.image !== image {
            blurOverlay?.image = image
        }
    }

    private func finishBlurAnimation() {
        cancelBlurAnimation()
        alpha = 0
        guard !isShown else { return }
        isHidden = true
    }

    func cancelBlurAnimation() {
        blurLink?.invalidate()
        blurLink = nil
        blurTask?.cancel()
        blurTask = nil
        blurOverlay?.removeFromSuperview()
        blurOverlay = nil
        blurLevels = []
    }
}
