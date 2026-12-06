import Foundation

@MainActor
extension BloomRootAPI {
    func loadThreadMessages(
        chatID: Int,
        messageID: Int,
        beforeID: Int,
        afterID: Int,
        count: Int
    ) async throws -> [DecryptedMessageWithReply] {
        do {
            return try await client.loadThreadMessages(
                chatID: chatID,
                messageID: messageID,
                beforeID: beforeID,
                afterID: afterID,
                count: count
            )
        } catch {
            if Self.isNotFound(error) {
                return []
            }
            throw error
        }
    }
}
