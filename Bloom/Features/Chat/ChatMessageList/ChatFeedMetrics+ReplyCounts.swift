import BloomCore

extension ChatFeedMetrics {
    mutating func updateRootRows(changed: [MessageRow.Update]) {
        for update in changed {
            guard case let .message(item, _, _) = update.row else { continue }
            if item.threadRootID == nil, item.id > 0 {
                rootRows[item.id] = (update.row, update.afterDay)
            } else {
                rootRows.removeValue(forKey: item.id)
            }
        }
    }

    func affectedRootIDs(changed: [MessageRow.Update], removed: [MessageRow.RowID]) -> Set<Int> {
        var ids = Set<Int>()
        for update in changed {
            if let oldKey = cache[update.row.id]?.replyKey {
                ids.insert(oldKey)
            }
            if let newKey = Self.replyKey(of: update.row) {
                ids.insert(newKey)
            }
        }
        for id in removed {
            if let oldKey = cache[id]?.replyKey {
                ids.insert(oldKey)
            }
        }
        return ids
    }

    static func rootRows(in rows: some Collection<MessageRow>) -> [Int: (row: MessageRow, afterDay: Bool)] {
        var result: [Int: (row: MessageRow, afterDay: Bool)] = [:]
        var iterator = rows.makeIterator()
        var current = iterator.next()
        while let row = current {
            let next = iterator.next()
            if case let .message(item, _, _) = row, item.threadRootID == nil, item.id > 0 {
                result[item.id] = (row, afterDay: next?.isDay ?? false)
            }
            current = next
        }
        return result
    }

    mutating func updateCounts(changed: [MessageRow.Update], removed: [MessageRow.RowID]) {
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
}
