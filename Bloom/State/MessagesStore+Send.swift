//
//  MessagesStore+Send.swift
//  Bloom
//

import Foundation
import OSLog

@MainActor
extension MessagesStore {
    func send(_ text: String) {
        let body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !body.isEmpty, let backend else { return }

        let pendingID = nextPendingID
        nextPendingID -= 1
        let target = replyTarget
        replyTarget = nil
        let item = MessageItem(
            id: pendingID,
            clientMessageId: UUID().uuidString,
            content: body,
            date: Self.formatted(.now),
            me: true,
            replyToID: target?.id,
            replyPreview: target?.content
        )
        markAppearing(item.renderID)
        appendItem(item)

        Task {
            await deliver(item, backend: backend)
        }
    }

    private func deliver(_ item: MessageItem, backend: any BloomAPI) async {
        do {
            try await createPendingChatIfNeeded(backend)

            let parentID = item.replyToID ?? -1
            let message = try await backend.sendMessage(
                chatID: chatID,
                content: item.content,
                clientMessageID: item.clientMessageId ?? "",
                replyToID: parentID > 0 ? parentID : -1
            )
            resolvePending(item, message: message)
            onMessageSent?(chatID, message)
        } catch {
            clearAppearing(item.renderID)
            removeItems { $0.id == item.id }
            Logger.bloom.error("message send failed: \(error, privacy: .public)")
        }
    }

    private func createPendingChatIfNeeded(_ backend: any BloomAPI) async throws {
        guard chatID < 0, let recipient = pendingRecipient else { return }
        let created = try await backend.createChat(with: recipient)
        let oldID = chatID
        chatID = created.id
        chat = created
        pendingRecipient = nil
        onChatCreated?(oldID, created)
    }

    private func resolvePending(_ item: MessageItem, message: DecryptedMessageWithReply) {
        guard let index = data.firstIndex(where: { $0.id == item.id }) else { return }
        guard !data.contains(where: { $0.id == message.id }) else {
            clearAppearing(item.renderID)
            removeItem(at: index)
            return
        }
        replaceItem(
            at: index,
            with: MessageItem(
                message,
                currentUserID: currentUserID,
                renderID: item.renderID,
                fallbackReplyToID: item.replyToID,
                fallbackReplyPreview: item.replyPreview
            )
        )
        noteSeen(message)
    }

    /// The server marks a message as read by the other side; the bubble shows the tick.
    func noteSeen(_ message: DecryptedMessageWithReply) {
        guard message.seen != nil else { return }
        lastSeenId = max(lastSeenId, message.id)
    }
}
