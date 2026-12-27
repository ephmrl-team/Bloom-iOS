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
        let center = CGPoint(x: panStartCenter.x + offset.x, y: panStartCenter.y + offset.y)
        if isBlob {
            let frame = CGRect(
                x: center.x - size.width / 2,
                y: center.y - size.height / 2,
                width: size.width,
                height: size.height
            )
            applyBlobFrame(frame, cornerRadius: 32)
        } else {
            applyDragFrame(size: size, center: center, scale: scale)
        }
        backgroundView.alpha = max(0.15, 1 - distance / 650)
    }

    private func applyDragFrame(size: CGSize, center: CGPoint, scale: CGFloat) {
        shadowContainer.bounds = CGRect(origin: .zero, size: size)
        shadowContainer.center = center
        setContentFrame(CGRect(origin: .zero, size: size))
        contentView.layer.cornerRadius = 32 * scale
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
            self.applyRestoredState()
        }
    }

    private func applyRestoredState() {
        backgroundView.alpha = 1
        if isBlob {
            applyBlobFrame(targetFrame, cornerRadius: 32)
        } else {
            shadowContainer.bounds = CGRect(origin: .zero, size: targetFrame.size)
            shadowContainer.center = CGPoint(x: targetFrame.midX, y: targetFrame.midY)
            setContentFrame(CGRect(origin: .zero, size: targetFrame.size))
            contentView.layer.cornerRadius = 32
            updateShadowPath(cornerRadius: 32)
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
            self.applyDismissedState(to: destination)
        } completion: { _ in
            self.finishDismiss()
        }
    }

    private func applyDismissedState(to destination: CGRect) {
        backgroundView.alpha = 0
        shadowContainer.layer.shadowOpacity = 0
        if isBlob {
            applyBlobFrame(destination, cornerRadius: destination.width / 2)
        } else {
            shadowContainer.frame = destination
            setContentFrame(CGRect(origin: .zero, size: destination.size))
            contentView.layer.cornerRadius = sourceCornerRadius
            updateShadowPath(cornerRadius: sourceCornerRadius)
        }
    }

    private func finishDismiss() {
        blobHost?.endPreview()
        cleanupPlayer()
        removeFromSuperview()
        onDismiss?()
    }

    private func cleanupPlayer() {
        player?.pause()
        looper?.disableLooping()
        videoView.playerLayer?.player = nil
        player = nil
        looper = nil
    }
}
