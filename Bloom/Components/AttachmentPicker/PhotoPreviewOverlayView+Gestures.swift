//
//  PhotoPreviewOverlayView+Gestures.swift
//  Bloom
//

@preconcurrency import AVFoundation
import UIKit

extension PhotoPreviewOverlayView {
    @objc func handleTap() {
        guard isInteractive, !isDismissing else { return }
        dismissPreview()
    }

    @objc func handlePan(_ gesture: UIPanGestureRecognizer) {
        guard !isDismissing else { return }
        let translation = gesture.translation(in: self)
        switch gesture.state {
        case .began:
            panStartCenter = shadowContainer.center
            panStartSize = shadowContainer.bounds.size
        case .changed:
            guard isInteractive else { return }
            applyDrag(translation: translation)
        case .ended, .cancelled:
            guard isInteractive else { return }
            let distance = hypot(translation.x, translation.y)
            let velocity = gesture.velocity(in: self)
            if gesture.state == .ended, distance > 100 || abs(velocity.y) > 700 {
                dismissPreview()
            } else {
                restoreFromDrag()
            }
        default:
            break
        }
    }

    private func applyDrag(translation: CGPoint) {
        let distance = hypot(translation.x, translation.y)
        let scale = max(0.55, 1 - distance / 900)
        let size = CGSize(width: panStartSize.width * scale, height: panStartSize.height * scale)
        let offset = CGPoint(x: translation.x * 0.65, y: translation.y * 0.65)
        shadowContainer.bounds = CGRect(origin: .zero, size: size)
        shadowContainer.center = CGPoint(x: panStartCenter.x + offset.x, y: panStartCenter.y + offset.y)
        setContentFrame(CGRect(origin: .zero, size: size))
        contentView.layer.cornerRadius = 32 * scale
        backgroundView.alpha = max(0.15, 1 - distance / 650)
        updateShadowPath(cornerRadius: 32 * scale)
    }

    private func restoreFromDrag() {
        UIView.animate(
            withDuration: 0.32,
            delay: 0,
            usingSpringWithDamping: 0.86,
            initialSpringVelocity: 0.2,
            options: [.allowUserInteraction, .beginFromCurrentState]
        ) {
            self.shadowContainer.bounds = CGRect(origin: .zero, size: self.targetFrame.size)
            self.shadowContainer.center = CGPoint(x: self.targetFrame.midX, y: self.targetFrame.midY)
            self.setContentFrame(CGRect(origin: .zero, size: self.targetFrame.size))
            self.contentView.layer.cornerRadius = 32
            self.backgroundView.alpha = 1
            self.updateShadowPath(cornerRadius: 32)
        }
    }

    func dismissPreview() {
        guard !isDismissing else { return }
        isDismissing = true
        isInteractive = false
        player?.pause()
        let destination = sourceFrameProvider() ?? sourceFrame
        UIView.animate(
            withDuration: 0.34,
            delay: 0,
            usingSpringWithDamping: 0.86,
            initialSpringVelocity: 0.2,
            options: [.allowUserInteraction, .beginFromCurrentState]
        ) {
            self.backgroundView.alpha = 0
            self.shadowContainer.frame = destination
            self.setContentFrame(CGRect(origin: .zero, size: destination.size))
            self.contentView.layer.cornerRadius = self.sourceCornerRadius
            self.shadowContainer.layer.shadowOpacity = 0
            self.updateShadowPath(cornerRadius: self.sourceCornerRadius)
        } completion: { _ in
            self.cleanupPlayer()
            self.removeFromSuperview()
            self.onDismiss?()
        }
    }

    private func cleanupPlayer() {
        player?.pause()
        looper?.disableLooping()
        videoView.playerLayer?.player = nil
        player = nil
        looper = nil
    }
}
