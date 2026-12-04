//
//  ChatMessageCell+Press.swift
//  Bloom
//

import UIKit

extension ChatMessageCell {
    @objc func handlePress(_ gesture: UILongPressGestureRecognizer) {
        guard let item, !item.isTyping else { return }
        switch gesture.state {
        case .began:
            UIView.animate(withDuration: 0.12) {
                self.bubble.alpha = 0.55
            }
            onLongPress?(item, bubble.convert(bubble.bounds, to: nil).standardized)
        case .ended, .cancelled, .failed:
            UIView.animate(withDuration: 0.12) {
                self.bubble.alpha = 1
            }
        default:
            break
        }
    }

    /// The typing row is about to leave the feed: fade it out before the batch collapses the row.
    func fadeOut(completion: @escaping @MainActor () -> Void) {
        let view: UIView = item?.isTyping == true ? typingBubble : bubble
        guard !UIAccessibility.isReduceMotionEnabled else {
            completion()
            return
        }
        UIView.animate(
            withDuration: 0.235,
            delay: 0,
            usingSpringWithDamping: 1,
            initialSpringVelocity: 0,
            options: [.beginFromCurrentState]
        ) {
            view.alpha = 0
            view.transform = CGAffineTransform(scaleX: 0.96, y: 0.96)
        } completion: { _ in
            completion()
        }
    }
}
