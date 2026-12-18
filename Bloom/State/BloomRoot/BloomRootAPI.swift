@preconcurrency import BloomRoot
import Foundation
import OSLog

@MainActor
final class BloomRootAPI: BloomAPI {
    var onChatsUpdate: (@MainActor (Data) -> Void)?
    var onUserUpdate: (@MainActor (User) -> Void)?
    var onConnectionUpdate: (@MainActor (Bool) -> Void)?
    var onMessageUpdate: (@MainActor (DecryptedMessageWithReply) -> Void)?
    var onMessagesSeen: (@MainActor (MessageSeenEvent) -> Void)?
    var onTypingUpdate: (@MainActor (TypingUpdateEvent) -> Void)?

    let client: BloomRootClient
    var cachedConnected = false
    private(set) var recoveryKeySaveFailed = false
    /// False until the first chat payload arrives, so a late connection can refill a skeleton screen.
    var hasReceivedChats = false
    var chatsObserver: BloomRootChatsObserver?
    var userObserver: BloomRootUserObserver?
    var connectionObserver: BloomRootConnectionListener?
    var messagesObserver: BloomRootMessagesObserver?
    var messagesSeenObserver: BloomRootMessagesSeenObserver?
    var typingObserver: BloomRootTypingObserver?

    var isConnected: Bool {
        cachedConnected
    }

    func bloomRootMemory() async -> BloomRootMemory {
        do {
            return try await client.run { client in
                let data = try client.memoryUsageJSON()
                return try BloomRootJSON.makeDecoder().decode(BloomRootMemory.self, from: data)
            }
        } catch {
            Logger.bloom.error("bloom-root memory stats failed: \(error, privacy: .public)")
            return .zero
        }
    }

    func bloomRootLogURL() -> URL? {
        let path = client.logFilePath
        guard !path.isEmpty, FileManager.default.fileExists(atPath: path) else { return nil }
        return URL(fileURLWithPath: path)
    }

    init(client: BloomRootClient) {
        self.client = client
    }

    func initialize() async throws {
        try await client.initialize()
    }

    func restoreSession() async throws -> Data? {
        try await client.restoreSession().userJSON
    }

    func register() async throws -> (recoveryPhrase: String?, userJSON: Data) {
        let result = try await client.register()
        guard let userJSON = result.userJSON else {
            throw BloomAPIError.missingPayload
        }

        saveRecoveryKey(result.rawRecoveryKey)
        return (try? MnemonicPhrase.phrase(fromRawKey: result.rawRecoveryKey), userJSON)
    }

    func login(recoveryKey: String) async throws -> Data {
        let rawKey = try MnemonicPhrase.rawKey(from: recoveryKey)
        let result = try await client.login(rawRecoveryKey: rawKey)
        guard let userJSON = result.userJSON else {
            throw BloomAPIError.missingPayload
        }

        saveRecoveryKey(rawKey)
        return userJSON
    }

    func sendMessage(
        chatID: Int,
        content: String,
        clientMessageID: String,
        replyToID: Int
    ) async throws -> DecryptedMessageWithReply {
        try await client.sendMessage(
            chatID: chatID,
            replyToID: replyToID,
            content: content,
            clientMessageID: clientMessageID
        )
    }

    func openChat(chatID: Int) async throws {
        try await client.openChat(chatID: chatID)
    }

    func closeChat(chatID: Int) async throws {
        try await client.closeChat(chatID: chatID)
    }

    func startTyping(chatID: Int) async throws {
        try await client.startTyping(chatID: chatID)
    }

    func stopTyping(chatID: Int) async throws {
        try await client.stopTyping(chatID: chatID)
    }

    func searchUsers(query: String) async throws -> [User] {
        try await client.searchUsers(query: query)
    }

    func createChat(with user: User) async throws -> ChatResponse {
        try await client.createChat(CreateChatRequest(userId: user.id))
    }

    func setChatMuted(chatID: Int, isMuted: Bool) async throws {
        try await client.setChatMuted(chatID: chatID, isMuted: isMuted)
    }

    func setChatPinned(chatID: Int, isPinned: Bool) async throws {
        try await client.setChatPinned(chatID: chatID, isPinned: isPinned)
    }

    func savedRecoveryKey() -> String? {
        ICloudKeychain.read()
    }

    func recoveryPhrase() -> String? {
        guard let rawKey = ICloudKeychain.read() else { return nil }
        return try? MnemonicPhrase.phrase(fromRawKey: rawKey)
    }

    func clearCredentials() {
        client.clearCredentials()
    }

    func clearRecoveryKey() {
        ICloudKeychain.delete()
        recoveryKeySaveFailed = false
    }

    func clearRecoveryKeySaveFailure() {
        recoveryKeySaveFailed = false
    }

    func freeMemory() {
        Task { [client] in
            _ = try? await client.run { $0.freeMemory() }
        }
    }

    static func isNotFound(_ error: Error) -> Bool {
        if (error as NSError).code == 404 {
            return true
        }
        let description = error.localizedDescription.lowercased()
        return description.contains("not found")
            || description.contains("status 404")
            || description.contains("status code 404")
            || description.contains("http 404")
    }

    private func saveRecoveryKey(_ rawKey: String) {
        do {
            try ICloudKeychain.save(rawKey)
            recoveryKeySaveFailed = false
        } catch {
            recoveryKeySaveFailed = true
            Logger.bloom.error("icloud keychain save failed: \(error, privacy: .public)")
        }
    }
}
