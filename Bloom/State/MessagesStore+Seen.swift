//
//  MessagesStore+Seen.swift
//  Bloom
//

import Foundation
import OSLog

@MainActor
extension MessagesStore {
    func markIncomingAsSeen() {
        guard chatID > 0,
              let lastIncomingID = data.reversed().first(where: { !$0.me && $0.id > 0 })?.id,
              !sentSeenIDs.contains(lastIncomingID)
        else {
            return
        }

        pendingSeenIDs.removeAll()
        pendingSeenIDs.insert(lastIncomingID)
        scheduleSeenFlush()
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
