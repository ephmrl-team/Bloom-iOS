//
//  ChatReplySwipeEvent.swift
//  Bloom
//

import BloomCore
import CoreGraphics

struct ChatReplySwipeEvent {
    enum Phase {
        case began
        case changed
        case ended
        case cancelled
    }

    let item: MessageItem
    let bubbleFrame: CGRect
    let progress: CGFloat
    let isTriggered: Bool
    let phase: Phase
}
