//
//  ChatListViewController+PinTint.swift
//  Bloom
//

import UIKit

extension ChatListViewController {
    func updatePinTint(pinned: Bool, reduceMotion: Bool) {
        let target: CGFloat = pinned ? 1 : 0
        guard hasAppliedPinTint else {
            hasAppliedPinTint = true
            pinTint = target
            pinnedBackgroundView.alpha = pinTint
            return
        }
        guard pinTint != target else {
            pinnedBackgroundView.alpha = pinTint
            return
        }
        guard !reduceMotion else {
            stopPinTween()
            pinTint = target
            pinnedBackgroundView.alpha = pinTint
            updateOverlay()
            return
        }
        startPinTween(to: target)
    }

    private func startPinTween(to target: CGFloat) {
        stopPinTween()
        pinFrom = pinTint
        pinTo = target
        pinStart = CACurrentMediaTime()
        let link = CADisplayLink(target: self, selector: #selector(stepPinTint))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 120, preferred: 120)
        link.add(to: .main, forMode: .common)
        pinDisplayLink = link
    }

    func stopPinTween() {
        pinDisplayLink?.invalidate()
        pinDisplayLink = nil
    }

    @objc private func stepPinTint() {
        let elapsed = CACurrentMediaTime() - pinStart
        let progress = min(max(elapsed / 0.22, 0), 1)
        let eased = progress * progress * (3 - 2 * progress)
        pinTint = pinFrom + (pinTo - pinFrom) * eased
        pinnedBackgroundView.alpha = pinTint
        updateOverlay()
        if progress >= 1 {
            pinTint = pinTo
            pinnedBackgroundView.alpha = pinTint
            stopPinTween()
        }
    }
}
