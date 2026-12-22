//
//  AvatarCropOverlayView+Layout.swift
//  Bloom
//

import UIKit

extension AvatarCropOverlayView {
    func updateCropFrame() {
        let availableHeight = max(bounds.height - Self.buttonAreaHeight - 2 * Self.cropInset, 1)
        let side = min(bounds.width, availableHeight)
        let contentHeight = bounds.height - Self.buttonAreaHeight
        cropFrame = CGRect(
            x: (bounds.width - side) * 0.5,
            y: (contentHeight - side) * 0.5,
            width: side,
            height: side
        )
    }

    func layoutButtonContainer() {
        buttonContainer.frame = CGRect(
            x: 0,
            y: bounds.height - Self.buttonAreaHeight,
            width: bounds.width,
            height: Self.buttonAreaHeight
        )
        let buttonY = Self.cropInset
        let cancelWidth = ceil(cancelButton.sizeThatFits(CGSize(width: 200, height: Self.buttonHeight)).width)
        let doneWidth = ceil(doneButton.sizeThatFits(CGSize(width: 200, height: Self.buttonHeight)).width)
        cancelButton.frame = CGRect(
            x: Self.cropInset,
            y: buttonY,
            width: cancelWidth,
            height: Self.buttonHeight
        )
        doneButton.frame = CGRect(
            x: bounds.width - Self.cropInset - doneWidth,
            y: buttonY,
            width: doneWidth,
            height: Self.buttonHeight
        )
    }

    func configureImage() {
        guard image.size.width > 0, image.size.height > 0 else { return }
        let scale = min(bounds.width / image.size.width, bounds.height / image.size.height)
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        baseFrame = CGRect(
            x: bounds.midX - size.width * 0.5,
            y: bounds.midY - size.height * 0.5,
            width: size.width,
            height: size.height
        )
        imageView.image = image
        imageView.frame = baseFrame
        currentScale = 1
        currentOffset = clampedOffset(.zero, scale: 1)
        updateImageTransform()
    }

    func updateImageTransform() {
        imageView.transform = CGAffineTransform(translationX: currentOffset.x, y: currentOffset.y)
            .scaledBy(x: currentScale, y: currentScale)
    }

    func clampedOffset(_ offset: CGPoint, scale: CGFloat) -> CGPoint {
        let halfWidth = baseFrame.width * scale * 0.5
        let halfHeight = baseFrame.height * scale * 0.5
        let centerX = clampedCenter(
            desired: baseFrame.midX + offset.x,
            half: halfWidth,
            cropMin: cropFrame.minX,
            cropMax: cropFrame.maxX
        )
        let centerY = clampedCenter(
            desired: baseFrame.midY + offset.y,
            half: halfHeight,
            cropMin: cropFrame.minY,
            cropMax: cropFrame.maxY
        )
        return CGPoint(x: centerX - baseFrame.midX, y: centerY - baseFrame.midY)
    }

    private func clampedCenter(
        desired: CGFloat,
        half: CGFloat,
        cropMin: CGFloat,
        cropMax: CGFloat
    ) -> CGFloat {
        let lower = cropMax - half
        let upper = cropMin + half
        guard lower <= upper else {
            return (cropMin + cropMax) * 0.5
        }
        return min(max(desired, lower), upper)
    }
}
