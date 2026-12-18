//
//  MessagesStore+Mutations.swift
//  Bloom
//

import DequeModule
import Foundation

@MainActor
extension MessagesStore {
    func replaceAll(_ items: [MessageItem]) {
        data = Deque(items)
        rebuildRows()
    }

    func appendItem(_ item: MessageItem) {
        // The typing bubble stays under a message sent while the peer is typing.
        if !item.isTyping, data.last?.isTyping == true {
            appendBeforeTyping(item)
        } else {
            appendResolved(item)
        }
    }

    private func appendResolved(_ item: MessageItem) {
        let oldCount = rows.count
        let oldLastID = rows.last?.id
        let oldLastWasDay = rows.last?.isDay == true
        let resolved = appendTracked(item)
        updateRowIndex(startingAt: max(0, oldCount - 1))
        var updates = rowUpdates(in: max(0, oldCount - 1) ..< rows.count)
        appendRootUpdate(for: resolved, to: &updates)
        var removed: [MessageRow.RowID] = []
        if oldLastWasDay, let oldLastID, rows.count < 2 || rows[rows.count - 2].id != oldLastID {
            removed.append(oldLastID)
        }
        publish(updates: updates, removed: removed, structureChanged: true)
    }

    private func appendTracked(_ item: MessageItem) -> MessageItem {
        let resolved = resolveThreadRoot(for: item)
        data.append(resolved)
        dataIndexByID[resolved.id] = data.count - 1
        noteClientID(resolved, at: data.count - 1)
        if !resolved.me, resolved.id > 0 {
            lastIncomingID = resolved.id
        }
        MessageGrouping.append(resolved, to: &rows)
        return resolved
    }

    func prependItems(_ items: [MessageItem]) {
        guard !items.isEmpty else { return }
        let oldCount = rows.count
        let oldFirstMessageID = rows.first(where: { !$0.isDay })?.id
        data.prepend(contentsOf: items)
        let changed = resolveThreadRootsInPlace()
        guard changed.isSubset(of: Set(items.map(\.renderID))) else {
            rebuildRows()
            return
        }
        let resolvedItems = Array(data.prefix(items.count))
        rebuildIndexes()
        MessageGrouping.prepend(resolvedItems, to: &rows)
        rebuildRowIndex()
        var updates = prependUpdates(oldCount: oldCount, oldFirstMessageID: oldFirstMessageID)
        for item in resolvedItems where item.replyToID != nil {
            appendRootUpdate(for: item, to: &updates)
        }
        publish(updates: updates, structureChanged: true)
    }

    func removeItem(at index: Int) {
        let item = data[index]
        if index == data.count - 1, item.isTyping, rows.last?.id == .message(item.renderID) {
            removeTypingTail(item, at: index)
            return
        }
        data.remove(at: index)
        rebuildRows()
    }

    func removeItems(where predicate: (MessageItem) -> Bool) {
        data.removeAll(where: predicate)
        rebuildRows()
    }

    func replaceItem(at index: Int, with item: MessageItem) {
        let old = data[index]
        data[index] = item
        updateIndexesForReplace(old: old, new: item, at: index)
        // shortcut: pending→confirmed keeps the day and author, so its group edges do not move.
        guard old.me == item.me,
              old.replyToID == item.replyToID, old.threadRootID == item.threadRootID,
              old.replyToID == nil || old.threadRootID != nil,
              old.renderID == item.renderID,
              Calendar.current.isDate(old.sentAt, inSameDayAs: item.sentAt),
              let rowIndex = rowIndexByRenderID[old.renderID],
              case let .message(_, isGroupStart, isGroupEnd) = rows[rowIndex]
        else {
            rebuildRows()
            return
        }
        rows[rowIndex] = .message(item: item, isGroupStart: isGroupStart, isGroupEnd: isGroupEnd)
        publish(updates: [rowUpdate(at: rowIndex)], typingMorph: old.isTyping && !item.isTyping)
    }

    func rebuildRows() {
        resolveThreadRootsInPlace()
        rows = MessageGrouping.rows(from: data)
        rebuildRowIndex()
        rebuildIndexes()
        publishFull()
    }

    // MARK: - Private helpers

    private func appendBeforeTyping(_ item: MessageItem) {
        guard let typingIndex = dataIndexByID[Self.typingItemID], typingIndex == data.count - 1,
              data[typingIndex].isTyping
        else {
            data.insert(resolveThreadRoot(for: item), at: max(0, data.count - 1))
            rebuildRows()
            return
        }
        let oldCount = rows.count
        let oldDayID = rows.count >= 2 && rows[rows.count - 2].isDay ? rows[rows.count - 2].id : nil
        let typing = removeTypingForInsert(at: typingIndex)
        let resolved = appendTracked(item)
        _ = appendTracked(typing)
        let start = max(0, oldCount - 3)
        updateRowIndex(startingAt: start)
        var updates = rowUpdates(in: start ..< rows.count)
        appendRootUpdate(for: resolved, to: &updates)
        var removed: [MessageRow.RowID] = []
        if let oldDayID, !rows.suffix(4).contains(where: { $0.id == oldDayID }) {
            removed.append(oldDayID)
        }
        publish(updates: updates, removed: removed, structureChanged: true)
    }

    private func removeTypingForInsert(at index: Int) -> MessageItem {
        let typing = data.removeLast()
        dataIndexByID.removeValue(forKey: typing.id)
        if let clientID = typing.clientMessageId, clientIndexByID[clientID] == index {
            clientIndexByID.removeValue(forKey: clientID)
        }
        if rows.last?.id == .message(typing.renderID) {
            rows.removeLast()
            if rows.last?.isDay == true {
                rows.removeLast()
            }
            if let lastIndex = rows.indices.last,
               case let .message(previous, start, _) = rows[lastIndex]
            {
                rows[lastIndex] = .message(item: previous, isGroupStart: start, isGroupEnd: true)
            }
        }
        return typing
    }

    private func removeTypingTail(_ item: MessageItem, at index: Int) {
        data.removeLast()
        dataIndexByID.removeValue(forKey: item.id)
        if let clientID = item.clientMessageId, clientIndexByID[clientID] == index {
            clientIndexByID.removeValue(forKey: clientID)
        }
        rowIndexByRenderID.removeValue(forKey: item.renderID)
        rows.removeLast()
        var removed: [MessageRow.RowID] = [.message(item.renderID)]
        if rows.last?.isDay == true {
            if let dayID = rows.last?.id {
                removed.append(dayID)
            }
            rows.removeLast()
        }
        var updates: [MessageRow.Update] = []
        if let lastIndex = rows.indices.last,
           case let .message(previous, start, _) = rows[lastIndex]
        {
            rows[lastIndex] = .message(item: previous, isGroupStart: start, isGroupEnd: true)
            updates.append(rowUpdate(at: lastIndex))
        }
        publish(updates: updates, removed: removed, structureChanged: true)
    }

    private func prependUpdates(oldCount: Int, oldFirstMessageID: MessageRow.RowID?) -> [MessageRow.Update] {
        if oldCount == 0 {
            return rowUpdates(in: 0 ..< rows.count)
        }
        if let oldFirstMessageID, let boundary = rows.firstIndex(where: { $0.id == oldFirstMessageID }) {
            return rowUpdates(in: 0 ..< boundary + 1)
        }
        return rowUpdates(in: 0 ..< rows.count)
    }
}
