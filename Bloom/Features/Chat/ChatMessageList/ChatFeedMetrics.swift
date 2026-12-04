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
        let afterDay: Bool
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
        for (index, row) in rows.enumerated() {
            let afterDay = index + 1 < rows.count && rows[index + 1].isDay
            if let cached = cache[row.id], cached.row == row, cached.afterDay == afterDay {
                updated[row.id] = cached
            } else {
                updated[row.id] = Self.row(for: row, width: width, afterDay: afterDay)
            }
        }
        cache = updated
    }

    func height(for row: MessageRow, width: CGFloat) -> CGFloat {
        cached(row, width: width).baseHeight
    }

    func bubble(for row: MessageRow, width: CGFloat) -> ChatBubbleMetrics? {
        cached(row, width: width).bubble
    }

    func baseHeight(for row: MessageRow, width: CGFloat) -> CGFloat {
        cached(row, width: width).baseHeight
    }

    private func cached(_ row: MessageRow, width: CGFloat) -> Row {
        cache[row.id] ?? Self.row(for: row, width: width, afterDay: false)
    }

    private static func row(for row: MessageRow, width: CGFloat, afterDay: Bool) -> Row {
        switch row {
        case .day:
            return Row(
                row: row,
                bubble: nil,
                baseHeight: ChatDayPillView.height + Theme.spacing.md * 2,
                afterDay: false
            )
        case let .message(item, isGroupStart, _):
            let bubble = ChatBubbleLayout.metrics(for: item, width: width)
            let top = afterDay ? 0 : (isGroupStart ? Theme.spacing.lg : Theme.spacing.micro)
            return Row(row: row, bubble: bubble, baseHeight: top + bubble.size.height, afterDay: afterDay)
        }
    }
}
