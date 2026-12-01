import Foundation

@MainActor
final class BloomRootAPI: BloomAPI {
    var onChatsUpdate: (@MainActor (Data) -> Void)?
    var onUserUpdate: (@MainActor (User) -> Void)?

    private let client: BloomRootClient

    init(client: BloomRootClient) {
        self.client = client
    }

    func initialize() throws {
        try client.initialize()
    }

    func restoreSession() throws -> Data? {
        throw BloomAPIError.notConnected
    }

    func register() async throws -> (recoveryPhrase: String?, userJSON: Data) {
        throw BloomAPIError.notConnected
    }

    func login(recoveryKey: String) async throws -> Data {
        throw BloomAPIError.notConnected
    }

    func messages(chatID: Int) async throws -> Data {
        throw BloomAPIError.notConnected
    }

    func sendMessage(chatID: Int, content: String) async throws -> Data {
        throw BloomAPIError.notConnected
    }

    func searchUsers(query: String) async throws -> Data {
        throw BloomAPIError.notConnected
    }

    func user(id: String) async throws -> Data {
        throw BloomAPIError.notConnected
    }

    func createChat(with user: User) async throws -> Data {
        throw BloomAPIError.notConnected
    }

    func savedRecoveryKey() -> String? {
        nil
    }

    func recoveryPhrase() -> String? {
        nil
    }

    func clearCredentials() {}

    func startSync() {}

    func stopSync() {}

    func startUserUpdates() {}

    func stopUserUpdates() {}
}
