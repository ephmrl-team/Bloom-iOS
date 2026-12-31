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

    var cache: [MessageRow.RowID: Row] = [:]
    var replyCounts: [Int: Int] = [:]
    var rootRows: [Int: (row: MessageRow, afterDay: Bool)] = [:]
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
        rootRows = Self.rootRows(in: rows)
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
        let affected = affectedRootIDs(changed: changed, removed: removed)
        updateCounts(changed: changed, removed: removed)
        if removed.isEmpty {
            updateRootRows(changed: changed)
        } else {
            rootRows = Self.rootRows(in: rows)
        }
        let changedIDs = Set(changed.map(\.row.id))
        for update in changed {
            let row = update.row
            cache[row.id] = measured(row, afterDay: update.afterDay, width: width)
        }
        for id in affected {
            guard let entry = rootRows[id], !changedIDs.contains(entry.row.id) else { continue }
            cache[entry.row.id] = measured(entry.row, afterDay: entry.afterDay, width: width)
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
        if let cached = cache[row.id],
           cached.fingerprint == Self.fingerprint(of: row, afterDay: afterDay, replyCount: replyCount)
        {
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

    static func replyKey(of row: MessageRow) -> Int? {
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
        if let cached = cache[row.id] {
            return cached
        }
        var replyCount = 0
        if case let .message(item, _, _) = row, showsReplyChrome {
            let loaded = replyCounts[item.id] ?? 0
            replyCount = item.threadRootID == nil ? max(loaded, item.threadReplyCount ?? 0) : loaded
        }
        return measureRow(for: row, width: width, afterDay: false, replyCount: replyCount)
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
            hasher.combine(item.attachments)
            hasher.combine(replyCount)
        }
        return hasher.finalize()
    }
}
