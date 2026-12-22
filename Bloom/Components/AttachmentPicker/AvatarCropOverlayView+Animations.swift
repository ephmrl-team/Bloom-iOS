//
//  AvatarCropOverlayView+Animations.swift
//  Bloom
//

import UIKit

extension AvatarCropOverlayView {
    func present() {
        layoutIfNeeded()
        imageView.contentMode = .scaleAspectFill
        imageView.frame = sourceFrame
        backgroundView.alpha = 0
        dimView.alpha = 0
        topBlurView.alpha = 0
        buttonContainer.alpha = 0
        UIView.animate(
            withDuration: 0.34,
            delay: 0,
            usingSpringWithDamping: 0.86,
            initialSpringVelocity: 0.2,
            options: [.allowUserInteraction, .beginFromCurrentState]
        ) {
            self.backgroundView.alpha = 1
            self.dimView.alpha = 1
            self.topBlurView.alpha = 1
            self.imageView.frame = self.baseFrame
        } completion: { _ in
            self.isInteractive = true
            self.showButtons()
        }
    }

    private func showButtons() {
        UIView.animate(withDuration: 0.18) {
            self.buttonContainer.alpha = 1
        }
    }

    @objc func cancelTapped() {
        animateOut { [weak self] in
            self?.onCancel?()
        }
    }

    @objc func doneTapped() {
        guard !isAnimatingOut, let data = croppedData() else { return }
        animateOut { [weak self] in
            self?.onComplete?(data)
        }
    }

    private func animateOut(completion: @escaping () -> Void) {
        guard !isAnimatingOut else { return }
        isAnimatingOut = true
        isInteractive = false
        let visibleFrame = imageView.convert(imageView.bounds, to: self)
        imageView.transform = .identity
        imageView.frame = visibleFrame
        let destination = sourceFrameProvider?() ?? sourceFrame
        UIView.animate(
            withDuration: 0.32,
            delay: 0,
            usingSpringWithDamping: 0.88,
            initialSpringVelocity: 0.2,
            options: [.allowUserInteraction, .beginFromCurrentState]
        ) {
            self.backgroundView.alpha = 0
            self.dimView.alpha = 0
            self.topBlurView.alpha = 0
            self.buttonContainer.alpha = 0
            self.imageView.frame = destination
        } completion: { _ in
            self.removeFromSuperview()
            completion()
        }
    }

    private func croppedData() -> Data? {
        let cropInImage = imageView.convert(cropFrame, from: self)
        let scaleX = image.size.width / max(imageView.bounds.width, 1)
        let scaleY = image.size.height / max(imageView.bounds.height, 1)
        let sourceRect = CGRect(
            x: cropInImage.minX * scaleX,
            y: cropInImage.minY * scaleY,
            width: cropInImage.width * scaleX,
            height: cropInImage.height * scaleY
        )
        guard sourceRect.width > 0, sourceRect.height > 0 else { return nil }
        return renderCrop(sourceRect: sourceRect)?.pngData()
    }

    private func renderCrop(sourceRect: CGRect) -> UIImage? {
        let pixelSide = (sourceRect.width * image.scale).rounded()
        let side = min(max(pixelSide, 1), 4096)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format)
        return renderer.image { context in
            UIColor.black.setFill()
            context.fill(CGRect(x: 0, y: 0, width: side, height: side))
            let ratio = side / sourceRect.width
            let drawRect = CGRect(
                x: -sourceRect.minX * ratio,
                y: -sourceRect.minY * ratio,
                width: image.size.width * ratio,
                height: image.size.height * ratio
            )
            image.draw(in: drawRect)
        }
    }
}
