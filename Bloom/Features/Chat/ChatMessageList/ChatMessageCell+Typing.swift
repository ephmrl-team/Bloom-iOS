//
//  ChatMessageCell+Typing.swift
//  Bloom
//

import UIKit

extension ChatMessageCell {
    func resetTypingBubble() {
        typingBubble.layer.removeAllAnimations()
        typingBubble.stop()
        typingBubble.transform = .identity
        typingBubble.alpha = 1
        typingBubble.isHidden = true
    }

    func configureTyping(metrics: ChatBubbleMetrics, state: ChatCellState, isGroupStart: Bool) {
        if isTypingMorphing {
            cancelTypingMorph()
        }
        layoutTypingBubble(metrics: metrics, state: state, isGroupStart: isGroupStart)
        typingBubble.isHidden = false
        typingBubble.start()
        bubble.isHidden = true
        blurView.isHidden = true
        showsStatus = false
        // Prepared before the cell is in the hierarchy: an animator started in `willDisplay`
        // does not run yet and snaps straight to the final frame.
        if let renderID, state.appearing.contains(renderID), !isAppearing {
            isAppearing = true
            typingBubble.alpha = 0
            typingBubble.transform = CGAffineTransform(translationX: 0, y: 24)
        } else if !isAppearing {
            typingBubble.alpha = 1
            typingBubble.transform = .identity
        }
    }

    func configureMessage(
        metrics: ChatBubbleMetrics,
        state: ChatCellState,
        isGroupStart: Bool,
        previous: (wasTyping: Bool, frame: CGRect)
    ) {
        guard let item else { return }
        if !previous.wasTyping, !isTypingMorphing {
            typingBubble.stop()
            typingBubble.isHidden = true
        }
        bubble.isHidden = false
        layoutBubble(metrics: metrics, state: state, isGroupStart: isGroupStart)
        bubble.apply(item: item, metrics: metrics, accent: state.accent)
        allowsBlur = !metrics.emoji
        if !isAppearing {
            blurView.isHidden = true
        }
        if previous.wasTyping {
            morphFromTyping(from: previous.frame)
        } else if !isTypingMorphing, let renderID, state.appearing.contains(renderID) {
            prepareAppearance()
        }
        applyStatus(item: item, metrics: metrics, state: state)
    }

    private func layoutTypingBubble(metrics: ChatBubbleMetrics, state: ChatCellState, isGroupStart: Bool) {
        let top = state.isAfterDay ? 0 : (isGroupStart ? Theme.spacing.lg : Theme.spacing.micro)
        let size = metrics.size
        let frame = CGRect(x: ChatBubbleLayout.horizontalMargin, y: top, width: size.width, height: size.height)
        bubbleFrame = frame
        typingBubble.frame = frame
    }

    /// The peer sent a message: the message starts on the typing bubble's on-screen rect and
    /// grows into its final frame while the typing bubble fades on the same bottom edge.
    private func morphFromTyping(from current: CGRect) {
        isAppearing = false
        let typingSize = typingBubble.bounds.size
        guard typingSize.width > 0, typingSize.height > 0,
              bubbleFrame.width > 0, bubbleFrame.height > 0,
              current.width > 0, current.height > 0,
              !UIAccessibility.isReduceMotionEnabled
        else {
            finishMorph()
            return
        }
        prepareMorph(current: current)
        startMorphAnimator()
    }

    private func startMorphAnimator() {
        isTypingMorphing = true
        // Same timing as the row-height animation in `applyInPlace`: the message's transform has
        // to advance with the cell's height, or the bubble's bottom drifts off the composer.
        UIView.animate(
            withDuration: ChatBubbleLayout.typingMorphDuration,
            delay: 0,
            usingSpringWithDamping: 1,
            initialSpringVelocity: 0,
            options: [.beginFromCurrentState, .allowUserInteraction]
        ) {
            self.typingBubble.alpha = 0
            self.bubble.alpha = 1
            self.bubble.transform = .identity
        } completion: { [weak self] _ in
            guard let self, self.isTypingMorphing else { return }
            self.finishMorph()
        }
    }

    private func prepareMorph(current: CGRect) {
        typingBubble.layer.removeAllAnimations()
        typingBubble.transform = .identity
        typingBubble.alpha = 1
        typingBubble.isHidden = false
        typingBubble.frame = current
        bubble.layer.removeAllAnimations()
        bubble.alpha = 0
        bubble.transform = morphTransform()
    }

    /// Starts the message at 88% of its real size anchored to its own bottom-left, then grows it
    /// into place. The bubble's bottom already sits on the typing bubble, so it only scales upward
    /// and never slides down onto the composer.
    private func morphTransform() -> CGAffineTransform {
        let scale: CGFloat = 0.88
        return CGAffineTransform(
            a: scale, b: 0, c: 0, d: scale,
            tx: -bubbleFrame.width * (1 - scale) / 2,
            ty: bubbleFrame.height * (1 - scale) / 2
        )
    }

    func cancelTypingMorph() {
        isTypingMorphing = false
        bubble.layer.removeAllAnimations()
        bubble.alpha = 1
        bubble.transform = .identity
        resetTypingBubble()
    }

    private func finishMorph() {
        isTypingMorphing = false
        typingBubble.isHidden = true
        typingBubble.stop()
        typingBubble.alpha = 1
        typingBubble.transform = .identity
        typingBubble.frame = .zero
        bubble.alpha = 1
        bubble.transform = .identity
    }
}
