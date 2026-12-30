//
//  ChatMessageCell+Swipe.swift
//  Bloom
//

import BloomCore
import UIKit

extension ChatMessageCell {
    func installSwipeGesture() {
        let swipe = UIPanGestureRecognizer(target: self, action: #selector(handleSwipe(_:)))
        swipe.delegate = self
        swipe.maximumNumberOfTouches = 1
        // The cell spans the full feed width, so the swipe starts anywhere on the row, not just on the bubble.
        contentView.addGestureRecognizer(swipe)
    }

    @objc func handleSwipe(_ gesture: UIPanGestureRecognizer) {
        guard let item, !item.isTyping else { return }
        switch gesture.state {
        case .began:
            beginSwipe(item: item)
        case .changed:
            guard isSwiping else { return }
            updateSwipe(translationX: gesture.translation(in: self).x, item: item)
        case .ended:
            guard isSwiping else { return }
            finishSwipe(item: item, triggered: ChatReplySwipeMetrics.isTriggered(swipeTranslation))
        case .cancelled, .failed:
            guard isSwiping else { return }
            finishSwipe(item: item, triggered: false)
        default:
            break
        }
    }

    func cancelSwipe(animated: Bool) {
        guard isSwiping else { return }
        isSwiping = false
        swipeTranslation = 0
        guard animated, !UIAccessibility.isReduceMotionEnabled else {
            applySwipeTranslation(0)
            return
        }
        UIView.animate(
            withDuration: ChatReplySwipeMetrics.settleDuration,
            delay: 0,
            usingSpringWithDamping: 0.82,
            initialSpringVelocity: 0,
            options: [.beginFromCurrentState, .allowUserInteraction]
        ) {
            self.applySwipeTranslation(0)
        }
    }

    private func beginSwipe(item: MessageItem) {
        guard !isSwiping, !bubble.isHidden else { return }
        isSwiping = true
        swipeTranslation = 0
        applySwipeTranslation(0)
        onReplySwipe?(event(item: item, progress: 0, triggered: false, phase: .began))
    }

    private func updateSwipe(translationX: CGFloat, item: MessageItem) {
        let translation = ChatReplySwipeMetrics.translation(for: translationX)
        swipeTranslation = translation
        applySwipeTranslation(translation)
        let progress = ChatReplySwipeMetrics.progress(for: translation)
        let triggered = ChatReplySwipeMetrics.isTriggered(translation)
        onReplySwipe?(event(item: item, progress: progress, triggered: triggered, phase: .changed))
    }

    private func finishSwipe(item: MessageItem, triggered: Bool) {
        isSwiping = false
        let progress = ChatReplySwipeMetrics.progress(for: swipeTranslation)
        onReplySwipe?(event(item: item, progress: progress, triggered: triggered, phase: .ended))
        settleSwipe()
    }

    private func settleSwipe() {
        let reduceMotion = UIAccessibility.isReduceMotionEnabled
        let duration = reduceMotion
            ? ChatReplySwipeMetrics.reduceMotionDuration
            : ChatReplySwipeMetrics.settleDuration
        UIView.animate(
            withDuration: duration,
            delay: 0,
            usingSpringWithDamping: reduceMotion ? 1 : 0.82,
            initialSpringVelocity: 0,
            options: [.beginFromCurrentState, .allowUserInteraction]
        ) {
            self.applySwipeTranslation(0)
        } completion: { _ in
            self.swipeTranslation = 0
        }
    }

    private func applySwipeTranslation(_ translationX: CGFloat) {
        let transform = CGAffineTransform(translationX: translationX, y: 0)
        bubble.transform = transform
        quoteView?.transform = transform
        threadView?.transform = transform
        blurView?.transform = transform
        statusHost?.transform = transform
    }

    private func event(
        item: MessageItem,
        progress: CGFloat,
        triggered: Bool,
        phase: ChatReplySwipeEvent.Phase
    ) -> ChatReplySwipeEvent {
        let frame = bubble.convert(bubble.bounds, to: nil)
        return ChatReplySwipeEvent(
            item: item,
            bubbleFrame: frame,
            progress: progress,
            isTriggered: triggered,
            phase: phase
        )
    }
}

extension ChatMessageCell: UIGestureRecognizerDelegate {
    override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard let pan = gestureRecognizer as? UIPanGestureRecognizer,
              let item, !item.isTyping,
              !bubble.isHidden, !isAppearing, !isTypingMorphing,
              bubble.layer.animationKeys()?.isEmpty ?? true
        else { return false }
        let velocity = pan.velocity(in: self)
        return velocity.x < 0 && abs(velocity.x) > abs(velocity.y)
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        false
    }
}
