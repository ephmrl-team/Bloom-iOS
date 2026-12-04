//
//  ChatFeedMetrics.swift
//  Bloom
//

import UIKit

/// Cached bubble sizes. Only new or changed rows are measured; scrolling never touches text layout.
struct ChatFeedMetrics {
    struct Row {
        let fingerprint: Int
        let bubble: ChatBubbleMetrics?
        let baseHeight: CGFloat
    }

    private var cache: [MessageRow.RowID: Row] = [:]
    private(set) var width: CGFloat = 0

    mutating func rebuild(rows: some Collection<MessageRow>, width: CGFloat) {
        guard width > 0 else { return }
        if width != self.width {
            self.width = width
            cache.removeAll()
        }
        var updated: [MessageRow.RowID: Row] = [:]
        updated.reserveCapacity(rows.count)
        var iterator = rows.makeIterator()
        var current = iterator.next()
        while let row = current {
            let next = iterator.next()
            let afterDay = next?.isDay ?? false
            let fingerprint = Self.fingerprint(of: row, afterDay: afterDay)
            if let cached = cache[row.id], cached.fingerprint == fingerprint {
                updated[row.id] = cached
            } else {
                updated[row.id] = Self.row(for: row, width: width, afterDay: afterDay)
            }
            current = next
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
        let fingerprint = fingerprint(of: row, afterDay: afterDay)
        switch row {
        case .day:
            return Row(
                fingerprint: fingerprint,
                bubble: nil,
                baseHeight: ChatDayPillView.height + Theme.spacing.md * 2
            )
        case let .message(item, isGroupStart, _):
            let bubble = ChatBubbleLayout.metrics(for: item, width: width)
            let top = afterDay ? 0 : (isGroupStart ? Theme.spacing.lg : Theme.spacing.micro)
            return Row(
                fingerprint: fingerprint,
                bubble: bubble,
                baseHeight: top + bubble.size.height
            )
        }
    }

    private static func fingerprint(of row: MessageRow, afterDay: Bool) -> Int {
        var hasher = Hasher()
        hasher.combine(row.id)
        hasher.combine(afterDay)
        if case let .message(item, isGroupStart, _) = row {
            hasher.combine(item.content)
            hasher.combine(item.date)
            hasher.combine(item.me)
            hasher.combine(item.isOnlyEmojis)
            hasher.combine(item.emojiSize)
            hasher.combine(item.isTyping)
            hasher.combine(isGroupStart)
        }
        return hasher.finalize()
    }
}
