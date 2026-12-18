//
//  MessagesStore+Seen.swift
//  Bloom
//

import DequeModule
import Foundation
import OSLog

@MainActor
extension MessagesStore {
    func markIncomingAsSeen() {
        guard chatID > 0, lastIncomingID > 0, !sentSeenIDs.contains(lastIncomingID) else {
            return
        }

        pendingSeenIDs.removeAll()
        pendingSeenIDs.insert(lastIncomingID)
        scheduleSeenFlush()
    }

    /// The other side read our messages: mark every own message up to the last read one.
    func applySeen(_ event: MessageSeenEvent) {
        guard event.chatId == chatID, event.lastReadMessageId > lastSeenId else { return }

        lastSeenId = event.lastReadMessageId
        var updates: [MessageRow.Update] = []
        for index in data.indices where data[index].me && data[index].id > 0
            && data[index].id <= lastSeenId && data[index].seenAt == nil
        {
            let old = data[index]
            let item = old.withSeenAt(event.seenAt)
            data[index] = item
            guard let rowIndex = rowIndexByRenderID[old.renderID],
                  case let .message(_, isGroupStart, isGroupEnd) = rows[rowIndex]
            else {
                rebuildRows()
                return
            }
            rows[rowIndex] = .message(item: item, isGroupStart: isGroupStart, isGroupEnd: isGroupEnd)
            updates.append(rowUpdate(at: rowIndex))
        }
        guard !updates.isEmpty else { return }
        publish(updates: updates)
    }

    private func scheduleSeenFlush() {
        seenFlushTask?.cancel()
        seenFlushTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            await self?.flushSeen()
        }
    }

    private func flushSeen() async {
        guard let backend, !pendingSeenIDs.isEmpty else { return }

        let ids = pendingSeenIDs.sorted()
        pendingSeenIDs.removeAll()
        sentSeenIDs.formUnion(ids)

        do {
            try await backend.markMessagesSeen(chatID: chatID, messageIDs: ids)
        } catch {
            sentSeenIDs.subtract(ids)
            pendingSeenIDs.formUnion(ids)
            Logger.bloom.error("mark messages seen failed: \(error, privacy: .public)")
        }
    }
}

extension MessageItem {
    func withSeenAt(_ seenAt: Date) -> MessageItem {
        MessageItem(
            id: id,
            clientMessageId: clientMessageId,
            content: content,
            date: date,
            sentAt: sentAt,
            me: me,
            renderID: renderID,
            seenAt: seenAt,
            isTyping: isTyping,
            replyToID: replyToID,
            replyPreview: replyPreview,
            threadRootID: threadRootID,
            threadReplyCount: threadReplyCount
        )
    }
}
