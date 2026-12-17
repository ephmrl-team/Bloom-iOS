//
//  ChatMessageCollectionController+ReplySwipe.swift
//  Bloom
//

import UIKit

extension ChatMessageCollectionController {
    func installReplySwipe() {
        replySwipeIndicator.frame = view.bounds
        replySwipeIndicator.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        replySwipeIndicator.isUserInteractionEnabled = false
        // Keep the glass container below the feed so its SwiftUI status pill keeps its own glass.
        view.insertSubview(replySwipeIndicator, at: 0)
    }

    func handleReplySwipe(_ event: ChatReplySwipeEvent) {
        let geometry = replyIndicatorGeometry(for: event.bubbleFrame)
        switch event.phase {
        case .began:
            replySwipeTriggered = false
            replySwipeIndicator.begin(centerY: geometry.centerY, bubbleMaxX: geometry.bubbleMaxX, accent: accent)
        case .changed:
            updateReplySwipe(event, centerY: geometry.centerY, bubbleMaxX: geometry.bubbleMaxX)
        case .ended:
            replySwipeTriggered = false
            replySwipeIndicator.end()
            if event.isTriggered {
                onReply?(event.item)
            }
        case .cancelled:
            replySwipeTriggered = false
            replySwipeIndicator.end()
        }
    }

    func cancelReplySwipe() {
        replySwipeTriggered = false
        replySwipeIndicator.end()
        for case let cell as ChatMessageCell in collectionView.visibleCells {
            cell.cancelSwipe(animated: false)
        }
    }

    private func updateReplySwipe(_ event: ChatReplySwipeEvent, centerY: CGFloat, bubbleMaxX: CGFloat) {
        let wasTriggered = replySwipeTriggered
        replySwipeTriggered = event.isTriggered
        replySwipeIndicator.update(
            centerY: centerY,
            bubbleMaxX: bubbleMaxX,
            progress: event.progress,
            triggered: event.isTriggered
        )
        if event.isTriggered, !wasTriggered {
            ChatMenuHaptics.replyThreshold()
        }
    }

    private func replyIndicatorGeometry(for bubbleFrame: CGRect) -> (centerY: CGFloat, bubbleMaxX: CGFloat) {
        let frame = view.convert(bubbleFrame, from: nil)
        let centerY = ChatReplySwipeMetrics.clampedCenterY(
            frame.midY,
            top: topInset + Theme.spacing.sm,
            bottom: view.bounds.maxY - bottomInset - Theme.spacing.sm,
            size: ChatReplySwipeMetrics.indicatorSize
        )
        return (centerY, frame.maxX)
    }
}
