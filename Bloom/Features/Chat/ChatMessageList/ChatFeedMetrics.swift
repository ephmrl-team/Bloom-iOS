//
//  ChatFeedMetrics.swift
//  Bloom
//

import UIKit

/// Cached bubble sizes. Only new or changed rows are measured; scrolling never touches text layout.
struct ChatFeedMetrics {
    struct Row {
        let row: MessageRow
        let bubble: ChatBubbleMetrics?
        let baseHeight: CGFloat
    }

    private var cache: [MessageRow.RowID: Row] = [:]
    private(set) var width: CGFloat = 0

    mutating func rebuild(rows: [MessageRow], width: CGFloat) {
        guard width > 0 else { return }
        if width != self.width {
            self.width = width
            cache.removeAll()
        }
        var updated: [MessageRow.RowID: Row] = [:]
        updated.reserveCapacity(rows.count)
        for row in rows {
            if let cached = cache[row.id], cached.row == row {
                updated[row.id] = cached
            } else {
                updated[row.id] = Self.row(for: row, width: width)
            }
        }
        cache = updated
    }

    func height(for row: MessageRow, seenID: Int, width: CGFloat) -> CGFloat {
        let metrics = cached(row, width: width)
        guard case let .message(item, _, isGroupEnd) = metrics.row,
              item.me, isGroupEnd, item.id > 0, item.id <= seenID
        else { return metrics.baseHeight }
        return metrics.baseHeight + Theme.spacing.sm + ceil(ChatBubbleLayout.readFont.lineHeight)
    }

    func bubble(for row: MessageRow, width: CGFloat) -> ChatBubbleMetrics? {
        cached(row, width: width).bubble
    }

    func baseHeight(for row: MessageRow, width: CGFloat) -> CGFloat {
        cached(row, width: width).baseHeight
    }

    private func cached(_ row: MessageRow, width: CGFloat) -> Row {
        cache[row.id] ?? Self.row(for: row, width: width)
    }

    private static func row(for row: MessageRow, width: CGFloat) -> Row {
        switch row {
        case .day:
            return Row(
                row: row,
                bubble: nil,
                baseHeight: ceil(ChatBubbleLayout.dayFont.lineHeight) + Theme.spacing.sm * 2
            )
        case let .message(item, isGroupStart, _):
            let bubble = ChatBubbleLayout.metrics(for: item, width: width)
            let top = isGroupStart ? Theme.spacing.lg : Theme.spacing.micro
            return Row(row: row, bubble: bubble, baseHeight: top + bubble.size.height)
        }
    }
}
