//
//  ChatVoiceMiniPlayerView+Blur.swift
//  Bloom
//

import CoreImage
import UIKit

extension ChatVoiceMiniPlayerView {
    func startBlurHide() -> Bool {
        guard let snapshot = makeSnapshot(), let sharp = CIImage(image: snapshot) else {
            return false
        }
        cancelBlurAnimation()
        sharpSnapshot = sharp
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
        guard let sharp = sharpSnapshot else { return }
        let filter = CIFilter(name: "CIGaussianBlur")
        filter?.setValue(sharp.clampedToExtent(), forKey: kCIInputImageKey)
        let scale = blurOverlay?.image?.scale ?? UIScreen.main.scale
        filter?.setValue(NSNumber(value: Double(16 * eased * scale)), forKey: kCIInputRadiusKey)
        guard let output = filter?.outputImage?.cropped(to: sharp.extent),
              let cgImage = ciContext.createCGImage(output, from: sharp.extent)
        else { return }
        blurOverlay?.image = UIImage(cgImage: cgImage, scale: scale, orientation: .up)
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
        blurOverlay?.removeFromSuperview()
        blurOverlay = nil
        sharpSnapshot = nil
    }
}
