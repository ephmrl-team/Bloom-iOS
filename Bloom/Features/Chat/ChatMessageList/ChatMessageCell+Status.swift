//
//  ChatMessageCell+Status.swift
//  Bloom
//

import BloomCore
import UIKit

extension ChatMessageCell {
    func resetStatus() {
        statusPill.reset()
        bubble.onTimePillTap = nil
        statusHost?.layer.removeAllAnimations()
        statusHost?.transform = .identity
        statusHost?.isHidden = true
        showsStatus = false
    }

    func applyStatus(item: MessageItem, metrics: ChatBubbleMetrics, state: ChatCellState) {
        let isSeen = item.id > 0 && (item.seenAt != nil || item.id <= state.seenID)
        // The newest own message keeps the pill; while it is unread, the newest read one keeps its too.
        showsStatus = item.me && (item.id == state.lastOwnID || item.id == state.lastReadOwnID)
        let phase: ChatStatusPillModel.Phase = item.id < 0 ? .sending : (isSeen ? .read : .sent)
        if metrics.emoji {
            let readTime = item.seenAt.map(MessagesStore.formatted)
            let expandedText = readTime.map { String(localized: "Read at \($0)") } ?? String(localized: "Read")
            updateEmojiStatus(
                phase: showsStatus ? phase : nil,
                accent: state.accent,
                expandedText: expandedText,
                expanded: state.isStatusExpanded
            )
            return
        }
        setEmojiStatus(nil, accent: state.accent, expandedText: "")
        guard showsStatus else {
            hideStatus()
            return
        }
        applyReceipt(item: item, state: state, phase: phase)
    }

    private func applyReceipt(
        item: MessageItem,
        state: ChatCellState,
        phase: ChatStatusPillModel.Phase
    ) {
        let text = item.seenAt.map(MessagesStore.formatted) ?? String(localized: "Read")
        let readTime = item.seenAt.map(MessagesStore.formatted)
        statusPill.configure(phase: phase, text: text, accent: state.accent, readTime: readTime)
        // The receipt hangs off the bubble's corner, never the reply badge: the badge grows the row
        // and the bubble rises, so an extra offset here would pin the pill while the bubble moves.
        let corner = CGPoint(
            x: bubbleFrame.maxX + ChatBubbleLayout.statusPillOffset,
            y: bubbleFrame.maxY + ChatBubbleLayout.statusPillOffset
        )
        let host = ensureStatusHost()
        host.pin(to: corner)
        statusPill.setExpanded(state.isStatusExpanded, animated: false)
        let renderID = item.renderID
        statusPill.onTap = { [weak self] in self?.onStatusTap?(renderID) }
        // A message that is still revealing gets its rise from `animateAppearance` with the bubble.
        setStatusOnTop(true)
        statusPill.show(hidden: state.appearing.contains(item.renderID))
    }

    private func updateEmojiStatus(
        phase: ChatStatusPillModel.Phase?,
        accent: AppAccent,
        expandedText: String,
        expanded: Bool
    ) {
        setEmojiStatus(phase, accent: accent, expandedText: expandedText)
        setStatusExpanded(phase != nil && expanded, animated: false)
        statusPill.hide(animated: false)
        statusHost?.isHidden = true
    }

    private func hideStatus() {
        guard statusPill.isVisible else { return }
        setStatusOnTop(true)
        statusPill.hide(animated: true)
    }
}
