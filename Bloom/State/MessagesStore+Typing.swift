import OSLog

@MainActor
extension MessagesStore {
    func startTyping() {
        guard chatID > 0, let backend else { return }
        let chatID = chatID

        Task {
            do {
                try await backend.startTyping(chatID: chatID)
            } catch {
                Logger.bloom.error("start typing failed: \(error, privacy: .public)")
            }
        }
    }

    func stopTyping() {
        guard chatID > 0, let backend else { return }
        let chatID = chatID

        Task {
            do {
                try await backend.stopTyping(chatID: chatID)
            } catch {
                Logger.bloom.error("stop typing failed: \(error, privacy: .public)")
            }
        }
    }
}
