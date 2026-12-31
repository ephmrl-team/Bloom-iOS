//
//  ChatScrollBottomAnimator.swift
//  Bloom
//

import UIKit

/// Critically damped spring glide matching SwiftUI's `.smooth` for scrolls to the newest message.
final class ChatScrollBottomAnimator {
    private weak var scrollView: UIScrollView?
    private nonisolated(unsafe) var displayLink: CADisplayLink?
    private var startY: CGFloat = 0
    private var targetY: CGFloat = 0
    private var startTime: CFTimeInterval = 0
    private var duration: TimeInterval = 0.5
    private var damping: Double = 9
    private var completion: (() -> Void)?

    var isAnimating: Bool {
        displayLink != nil
    }

    deinit {
        displayLink?.invalidate()
    }

    func attach(_ scrollView: UIScrollView) {
        self.scrollView = scrollView
    }

    func animate(
        to targetY: CGFloat,
        duration: TimeInterval = 0.5,
        damping: Double = 9,
        completion: (() -> Void)? = nil
    ) {
        guard let scrollView else {
            completion?()
            return
        }
        if displayLink != nil, abs(self.targetY - targetY) < 0.5 {
            appendCompletion(completion)
            return
        }
        cancel(runCompletion: true)
        let startY = scrollView.contentOffset.y
        if abs(targetY - startY) <= 0.5 || UIAccessibility.isReduceMotionEnabled {
            scrollView.contentOffset.y = targetY
            completion?()
            return
        }
        self.damping = damping
        begin(from: startY, to: targetY, duration: duration, completion: completion)
    }

    private func begin(
        from startY: CGFloat,
        to targetY: CGFloat,
        duration: TimeInterval,
        completion: (() -> Void)?
    ) {
        self.startY = startY
        self.targetY = targetY
        self.duration = max(0.01, duration)
        self.completion = completion
        startTime = CACurrentMediaTime()
        if let scrollView {
            startLink(for: scrollView)
        }
        step()
    }

    private func appendCompletion(_ completion: (() -> Void)?) {
        guard let completion else { return }
        let previous = self.completion
        self.completion = {
            previous?()
            completion()
        }
    }

    private func startLink(for scrollView: UIScrollView) {
        let link = CADisplayLink(target: self, selector: #selector(step))
        if let maxRate = scrollView.window?.screen.maximumFramesPerSecond, maxRate > 60 {
            let rate = Float(maxRate)
            link.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: rate, preferred: rate)
        }
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    func cancel(runCompletion: Bool = false) {
        guard displayLink != nil || completion != nil else { return }
        displayLink?.invalidate()
        displayLink = nil
        let completion = completion
        self.completion = nil
        if runCompletion {
            completion?()
        }
    }

    @objc private func step() {
        guard let scrollView, !scrollView.isTracking, !scrollView.isDragging else {
            cancel(runCompletion: true)
            return
        }
        let elapsed = CACurrentMediaTime() - startTime
        let raw = min(max(elapsed / duration, 0), 1)
        // Critically damped spring: zero bounce, settles softly like SwiftUI's `.smooth`.
        let damped = raw * damping
        let eased = 1 - (1 + damped) * exp(-damped)
        if raw >= 1 {
            scrollView.contentOffset.y = targetY
            let completion = completion
            self.completion = nil
            displayLink?.invalidate()
            displayLink = nil
            completion?()
            return
        }
        scrollView.contentOffset.y = startY + (targetY - startY) * CGFloat(eased)
    }
}
