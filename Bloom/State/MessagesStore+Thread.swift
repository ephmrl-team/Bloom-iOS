import Foundation
import OSLog

extension MessagesStore {
    /// Loads a thread through the SDK. The SDK reads its cache first, falls back
    /// to the server, and returns the root message object together with its replies.
    func loadThread(_ messageID: Int, count: Int = 100) async {
        guard let backend, chatID > 0, messageID > 0 else { return }

        do {
            let messages = try await backend.loadThreadMessages(
                chatID: chatID,
                messageID: messageID,
                beforeID: 0,
                afterID: 0,
                count: count
            )
            guard !messages.isEmpty else { return }
            mergeData(with: messages)
            markIncomingAsSeen()
        } catch {
            Logger.bloom.error("thread load failed: \(error, privacy: .public)")
        }
    }
}
