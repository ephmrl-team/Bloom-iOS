@preconcurrency import BloomKit
import Foundation

extension BloomRootClient {
    func loadMessages(chatID: Int, beforeID: Int = 0) async throws -> [DecryptedMessageWithReply] {
        let data = try await run { client in
            try client.loadMessages(chatID, beforeID: beforeID)
        }
        return try BloomRootJSON.makeDecoder().decode([DecryptedMessageWithReply].self, from: data)
    }

    func sendMessage(
        chatID: Int,
        replyToID: Int = -1,
        content: String
    ) async throws -> DecryptedMessageWithReply {
        let data = try await run { client in
            try client.sendMessage(chatID, replyToID: replyToID, content: content)
        }
        return try BloomRootJSON.makeDecoder().decode(DecryptedMessageWithReply.self, from: data)
    }

    func registerMessagesListener(_ listener: ClientMessagesListenerProtocol?) {
        client.register(listener)
    }

    func unregisterMessagesListener() {
        client.unregisterMessagesListener()
    }
}
