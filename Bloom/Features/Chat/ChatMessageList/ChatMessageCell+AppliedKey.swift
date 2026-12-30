//
//  ChatMessageCell+AppliedKey.swift
//  Bloom
//

import BloomCore
import UIKit

struct ChatMessageCellAppliedKey: Equatable {
    let item: MessageItem
    let metrics: ChatBubbleMetrics
    let isGroupStart: Bool
    let seenID: Int
    let lastOwnID: Int
    let lastReadOwnID: Int
    let isLifted: Bool
    let isTransferred: Bool
    let accent: AppAccent
    let clearGlass: Bool
    let width: CGFloat
    let isAppearing: Bool
    let isStatusExpanded: Bool
    let isAfterDay: Bool
    let glassIncoming: Bool
    let isUnsent: Bool
    let isPeerRecording: Bool
}

extension ChatMessageCell {
    func appliedKey(
        item: MessageItem,
        metrics: ChatBubbleMetrics,
        isGroupStart: Bool,
        state: ChatCellState
    ) -> ChatMessageCellAppliedKey {
        ChatMessageCellAppliedKey(
            item: item,
            metrics: metrics,
            isGroupStart: isGroupStart,
            seenID: item.me ? state.seenID : 0,
            lastOwnID: item.me ? state.lastOwnID : 0,
            lastReadOwnID: item.me ? state.lastReadOwnID : 0,
            isLifted: state.isLifted,
            isTransferred: state.isTransferred,
            accent: state.accent,
            clearGlass: state.clearGlass,
            width: state.width,
            isAppearing: state.appearing.contains(item.renderID),
            isStatusExpanded: item.me ? state.isStatusExpanded : false,
            isAfterDay: state.isAfterDay,
            glassIncoming: state.glassIncoming,
            isUnsent: item.me ? state.isUnsent : false,
            isPeerRecording: state.isPeerRecording
        )
    }
}
