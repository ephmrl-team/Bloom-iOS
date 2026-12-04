//
//  ChatMessageCell+Status.swift
//  Bloom
//

import UIKit

extension ChatMessageCell {
    func applyStatus(item: MessageItem, metrics: ChatBubbleMetrics, state: ChatCellState) {
        let isSeen = item.id > 0 && (item.seenAt != nil || item.id <= state.seenID)
        // The newest own message keeps the pill; while it is unread, the newest read one keeps its too.
        showsStatus = item.me && (item.id == state.lastOwnID || item.id == state.lastReadOwnID)
        guard showsStatus else {
            hideStatus()
            return
        }
        let phase: ChatStatusPillModel.Phase = item.id < 0 ? .sending : (isSeen ? .read : .sent)
        let text = item.seenAt.map(MessagesStore.formatted) ?? String(localized: "Read")
        statusPill.configure(phase: phase, text: text, accent: state.accent)

        // An emoji bubble has no corner of its own: its time pill sits in the bottom-right. Put the
        // receipt beside it at the bottom instead of above it, where a tall emoji leaves it mid-height.
        let corner = metrics.emoji
            ? CGPoint(
                x: bubbleFrame.minX + metrics.timeFrame.minX - 2,
                y: bubbleFrame.maxY - 2
            )
            : CGPoint(
                x: bubbleFrame.maxX + ChatBubbleLayout.statusPillOffset,
                y: bubbleFrame.maxY + ChatBubbleLayout.statusPillOffset
            )
        statusHost.pin(to: corner)
        statusPill.setExpanded(state.isStatusExpanded, animated: false)

        let renderID = item.renderID
        statusPill.onTap = { [weak self] in self?.onStatusTap?(renderID) }
        // A message that is still revealing gets its rise from `animateAppearance` with the bubble.
        setStatusOnTop(true)
        statusPill.show(hidden: state.appearing.contains(item.renderID))
    }

    func setStatusExpanded(_ expanded: Bool, animated: Bool) {
        statusPill.setExpanded(expanded, animated: animated)
    }

    private func hideStatus() {
        guard statusPill.isVisible else { return }
        setStatusOnTop(true)
        statusPill.hide(animated: true)
    }
}
