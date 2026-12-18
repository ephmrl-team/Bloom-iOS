//
//  MessagesStore+RowUpdates.swift
//  Bloom
//

import DequeModule
import Foundation

@MainActor
extension MessagesStore {
    // MARK: - Shared helpers

    func message(withID id: Int) -> MessageItem? {
        guard let index = dataIndexByID[id], data.indices.contains(index) else { return nil }
        return data[index]
    }

    func rowUpdate(at index: Int) -> MessageRow.Update {
        let afterDay = index + 1 < rows.count && rows[index + 1].isDay
        return MessageRow.Update(row: rows[index], afterDay: afterDay)
    }

    func rowUpdates(in range: Range<Int>) -> [MessageRow.Update] {
        let lower = max(0, range.lowerBound)
        let upper = min(rows.count, range.upperBound)
        guard lower < upper else { return [] }
        return (lower ..< upper).map { rowUpdate(at: $0) }
    }

    func appendRootUpdate(for item: MessageItem, to updates: inout [MessageRow.Update]) {
        guard item.replyToID != nil,
              let root = message(withID: item.threadID),
              root.threadRootID == nil,
              let index = rowIndexByRenderID[root.renderID]
        else { return }
        let update = rowUpdate(at: index)
        if !updates.contains(where: { $0.row.id == update.row.id }) {
            updates.append(update)
        }
    }

    func publish(
        updates: [MessageRow.Update],
        removed: [MessageRow.RowID] = [],
        structureChanged: Bool = false,
        typingMorph: Bool = false
    ) {
        hasMessages = !data.isEmpty
        rowUpdates = updates
        removedRowIDs = removed
        rowsStructureChanged = structureChanged
        rowsTypingMorph = typingMorph
        rowsRevision += 1
    }

    func noteClientID(_ item: MessageItem, at index: Int) {
        if let clientID = item.clientMessageId, !clientID.isEmpty {
            clientIndexByID[clientID] = index
        }
    }

    func updateIndexesForReplace(old: MessageItem, new: MessageItem, at index: Int) {
        if old.id != new.id {
            if dataIndexByID[old.id] == index {
                dataIndexByID.removeValue(forKey: old.id)
            }
            dataIndexByID[new.id] = index
        }
        if old.clientMessageId != new.clientMessageId {
            if let oldClient = old.clientMessageId, clientIndexByID[oldClient] == index {
                clientIndexByID.removeValue(forKey: oldClient)
            }
            noteClientID(new, at: index)
        }
        if old.id == lastIncomingID, new.me || new.id <= 0 {
            lastIncomingID = lastIncomingMessageID()
        } else if !new.me, new.id > 0, new.id >= lastIncomingID {
            lastIncomingID = new.id
        }
    }

    func updateRowIndex(startingAt start: Int) {
        guard start < rows.count else { return }
        for index in start ..< rows.count {
            if case let .message(item, _, _) = rows[index] {
                rowIndexByRenderID[item.renderID] = index
            }
        }
    }

    func rebuildRowIndex() {
        rowIndexByRenderID.removeAll(keepingCapacity: true)
        for (index, row) in rows.enumerated() {
            if case let .message(item, _, _) = row {
                rowIndexByRenderID[item.renderID] = index
            }
        }
    }

    func rebuildIndexes() {
        dataIndexByID.removeAll(keepingCapacity: true)
        clientIndexByID.removeAll(keepingCapacity: true)
        for (index, item) in data.enumerated() {
            dataIndexByID[item.id] = index
            noteClientID(item, at: index)
        }
        lastIncomingID = lastIncomingMessageID()
    }

    func lastIncomingMessageID() -> Int {
        data.reversed().first(where: { !$0.me && $0.id > 0 })?.id ?? 0
    }

    func publishFull() {
        hasMessages = !data.isEmpty
        rowUpdates = nil
        removedRowIDs = []
        rowsStructureChanged = true
        rowsTypingMorph = false
        rowsRevision += 1
    }
}
