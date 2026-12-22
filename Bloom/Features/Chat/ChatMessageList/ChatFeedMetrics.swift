//
//  ChatFeedMetrics.swift
//  Bloom
//

import BloomCore
import UIKit

/// Cached bubble sizes. Only new or changed rows are measured; scrolling never touches text layout.
struct ChatFeedMetrics {
    struct Row {
        let fingerprint: Int
        let bubble: ChatBubbleMetrics?
        let baseHeight: CGFloat
        let replyKey: Int?
    }

    private var cache: [MessageRow.RowID: Row] = [:]
    private var replyCounts: [Int: Int] = [:]
    private(set) var width: CGFloat = 0
    /// The thread list shows bare bubbles: no quote above, no reply count below.
    var showsReplyChrome = true

    mutating func rebuild(rows: some Collection<MessageRow>, width: CGFloat) {
        guard width > 0 else { return }
        if width != self.width {
            self.width = width
            cache.removeAll()
        }
        replyCounts = Self.replyCounts(in: rows)
        var updated: [MessageRow.RowID: Row] = [:]
        updated.reserveCapacity(rows.count)
        var iterator = rows.makeIterator()
        var current = iterator.next()
        while let row = current {
            let next = iterator.next()
            updated[row.id] = measured(row, afterDay: next?.isDay ?? false, width: width)
            current = next
        }
        cache = updated
    }

    /// Applies only the rows the store reported as changed, so a new message does not re-measure the feed.
    mutating func update(
        rows: some Collection<MessageRow>,
        width: CGFloat,
        changed: [MessageRow.Update],
        removed: [MessageRow.RowID]
    ) {
        guard width > 0 else { return }
        guard width == self.width else {
            rebuild(rows: rows, width: width)
            return
        }
        updateCounts(changed: changed, removed: removed)
        for update in changed {
            let row = update.row
            cache[row.id] = measured(row, afterDay: update.afterDay, width: width)
        }
    }

    private mutating func updateCounts(changed: [MessageRow.Update], removed: [MessageRow.RowID]) {
        for id in removed {
            guard let old = cache.removeValue(forKey: id) else { continue }
            if let replyKey = old.replyKey {
                decrement(replyKey)
            }
        }
        for update in changed {
            let newKey = Self.replyKey(of: update.row)
            let oldKey = cache[update.row.id]?.replyKey
            guard newKey != oldKey else { continue }
            if let oldKey {
                decrement(oldKey)
            }
            if let newKey {
                replyCounts[newKey, default: 0] += 1
            }
        }
    }

    private mutating func decrement(_ key: Int) {
        guard let count = replyCounts[key] else { return }
        if count <= 1 {
            replyCounts.removeValue(forKey: key)
        } else {
            replyCounts[key] = count - 1
        }
    }

    /// Reuses the cached row when nothing it shows has changed.
    private func measured(_ row: MessageRow, afterDay: Bool, width: CGFloat) -> Row {
        let replyKey = Self.replyKey(of: row)
        var replyCount = 0
        if case let .message(item, _, _) = row, showsReplyChrome {
            let loaded = replyCounts[item.id] ?? 0
            // The server knows about replies outside the loaded window; only roots show the badge.
            replyCount = item.threadRootID == nil ? max(loaded, item.threadReplyCount ?? 0) : loaded
        }
        let fingerprint = Self.fingerprint(of: row, afterDay: afterDay, replyCount: replyCount)
        if let cached = cache[row.id], cached.fingerprint == fingerprint {
            return Row(
                fingerprint: cached.fingerprint,
                bubble: cached.bubble,
                baseHeight: cached.baseHeight,
                replyKey: replyKey
            )
        }
        return measureRow(for: row, width: width, afterDay: afterDay, replyCount: replyCount)
    }

    private static func replyCounts(in rows: some Sequence<MessageRow>) -> [Int: Int] {
        var counts: [Int: Int] = [:]
        for case let .message(item, _, _) in rows where item.replyToID != nil {
            counts[item.threadID, default: 0] += 1
        }
        return counts
    }

    private static func replyKey(of row: MessageRow) -> Int? {
        guard case let .message(item, _, _) = row, item.replyToID != nil else { return nil }
        return item.threadID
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
        cache[row.id] ?? measureRow(for: row, width: width, afterDay: false, replyCount: 0)
    }

    private func measureRow(
        for row: MessageRow,
        width: CGFloat,
        afterDay: Bool,
        replyCount: Int
    ) -> Row {
        let fingerprint = Self.fingerprint(of: row, afterDay: afterDay, replyCount: replyCount)
        let replyKey = Self.replyKey(of: row)
        switch row {
        case .day:
            return Row(
                fingerprint: fingerprint,
                bubble: nil,
                baseHeight: ChatDayPillView.height + Theme.spacing.md * 2,
                replyKey: replyKey
            )
        case let .message(item, isGroupStart, _):
            let bubble = ChatBubbleLayout.metrics(
                for: item,
                width: width,
                replyCount: replyCount,
                showsReplyChrome: showsReplyChrome
            )
            let top = afterDay ? 0 : (isGroupStart ? Theme.spacing.lg : Theme.spacing.micro)
            return Row(
                fingerprint: fingerprint,
                bubble: bubble,
                baseHeight: top + bubble.contentHeight,
                replyKey: replyKey
            )
        }
    }

    private static func fingerprint(of row: MessageRow, afterDay: Bool, replyCount: Int) -> Int {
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
            hasher.combine(item.replyPreview)
            hasher.combine(item.threadRootID)
            hasher.combine(item.threadReplyCount)
            hasher.combine(item.preview)
            hasher.combine(replyCount)
        }
        return hasher.finalize()
    }
}
