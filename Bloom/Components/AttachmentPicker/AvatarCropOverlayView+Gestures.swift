//
//  AvatarCropOverlayView+Gestures.swift
//  Bloom
//

import UIKit

extension AvatarCropOverlayView {
    @objc func handlePan(_ gesture: UIPanGestureRecognizer) {
        guard isInteractive, !isAnimatingOut else { return }
        switch gesture.state {
        case .began:
            lastPanTranslation = .zero
        case .changed:
            let translation = gesture.translation(in: self)
            let delta = CGPoint(
                x: translation.x - lastPanTranslation.x,
                y: translation.y - lastPanTranslation.y
            )
            lastPanTranslation = translation
            let proposed = CGPoint(x: currentOffset.x + delta.x, y: currentOffset.y + delta.y)
            currentOffset = clampedOffset(proposed, scale: currentScale)
            updateImageTransform()
        default:
            break
        }
    }

    @objc func handlePinch(_ gesture: UIPinchGestureRecognizer) {
        guard isInteractive, !isAnimatingOut else { return }
        switch gesture.state {
        case .began:
            lastPinchScale = gesture.scale
        case .changed:
            let ratio = gesture.scale / max(lastPinchScale, 0.001)
            lastPinchScale = gesture.scale
            let newScale = min(max(currentScale * ratio, 1), 4)
            let appliedRatio = newScale / max(currentScale, 0.001)
            currentScale = newScale
            let proposed = CGPoint(
                x: currentOffset.x * appliedRatio,
                y: currentOffset.y * appliedRatio
            )
            currentOffset = clampedOffset(proposed, scale: newScale)
            updateImageTransform()
        default:
            break
        }
    }
}
