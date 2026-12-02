//
//  BloomAPI.swift
//  Bloom
//

import Foundation

@MainActor
protocol BloomAPI: AnyObject {
    var onChatsUpdate: (@MainActor (Data) -> Void)? { get set }
    var onUserUpdate: (@MainActor (User) -> Void)? { get set }
    var onConnectionUpdate: (@MainActor (Bool) -> Void)? { get set }
    var onMessageUpdate: (@MainActor (DecryptedMessageWithReply) -> Void)? { get set }
    var isConnected: Bool { get }

    func initialize() throws
    func restoreSession() async throws -> Data?
    func register() async throws -> (recoveryPhrase: String?, userJSON: Data)
    func login(recoveryKey: String) async throws -> Data
    func messages(chatID: Int, beforeID: Int, sourceType: String) async throws -> Data
    func syncMessages(chatID: Int, afterID: Int) async throws -> Data
    func markMessagesSeen(chatID: Int, messageIDs: [Int]) async throws
    func sendMessage(chatID: Int, content: String, clientMessageID: String) async throws -> Data
    func searchUsers(query: String) async throws -> Data
    func user(id: String) async throws -> Data
    func createChat(with user: User) async throws -> Data
    func savedRecoveryKey() -> String?
    func recoveryPhrase() -> String?
    func clearCredentials()

    func startSync()
    func stopSync()
    func startUserUpdates()
    func stopUserUpdates()
}
