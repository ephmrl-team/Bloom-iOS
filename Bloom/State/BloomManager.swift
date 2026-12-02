//
//  BloomManager.swift
//  Bloom
//

import Foundation
import Observation
import OSLog

@Observable
@MainActor
final class BloomManager {
    enum Startup {
        case starting
        case ready
        case failed
    }

    var currentUser: User?
    var conversations: [ChatResponse] = []
    private(set) var startup: Startup = .starting
    private(set) var startupError: String?
    private(set) var hasRestoredSession = false
    private(set) var hasLoadedChats = false
    private(set) var hasChatListError = false
    private(set) var isConnected = false

    @ObservationIgnored private let backend: any BloomAPI
    @ObservationIgnored private weak var activeMessagesStore: MessagesStore?
    private var nextPendingChatID = -1
    private var pendingChats: [Int: ChatResponse] = [:]

    init(backend: any BloomAPI) {
        self.backend = backend
        isConnected = backend.isConnected

        backend.onUserUpdate = { [weak self] user in
            self?.currentUser = user
        }

        backend.onConnectionUpdate = { [weak self] connected in
            guard let self else { return }

            let wasConnected = isConnected
            isConnected = connected

            if connected, !wasConnected, let store = activeMessagesStore {
                Task { await store.sync() }
            }
        }

        backend.onMessageUpdate = { [weak self] message in
            self?.handleIncomingMessage(message)
        }

        Task { await start() }
    }

    func start() async {
        startup = .starting
        startupError = nil
        do {
            try backend.initialize()
        } catch {
            Logger.bloom.error("backend failed to start: \(error, privacy: .public)")
            startupError = error.localizedDescription
            startup = .failed
            return
        }

        await restoreSession()

        startup = .ready
    }

    /// A missing or expired session is a normal state: the app opens on the welcome screen.
    private func restoreSession() async {
        guard let data = try? await backend.restoreSession() else { return }

        do {
            let user = try BloomRootJSON.makeDecoder().decode(User.self, from: data)
            hasRestoredSession = true
            setupSession(user: user)
        } catch {
            Logger.bloom.error("restored session decode failed: \(error, privacy: .public)")
        }
    }

    func registerUser() async -> (user: User?, mnemonic: String?) {
        let result: (recoveryPhrase: String?, userJSON: Data)
        do {
            result = try await backend.register()
        } catch {
            Logger.bloom.error("register failed: \(error, privacy: .public)")
            return (nil, nil)
        }

        do {
            let user = try BloomRootJSON.makeDecoder().decode(User.self, from: result.userJSON)
            setupSession(user: user)
            return (user, result.recoveryPhrase)
        } catch {
            // The account exists now and the phrase is the only way back into it:
            // hand it over even though the session could not be set up.
            Logger.bloom.error("registered user decode failed: \(error, privacy: .public)")
            return (nil, result.recoveryPhrase)
        }
    }

    func loginUser(recoveryKey: String? = nil) async -> User? {
        guard let key = recoveryKey ?? backend.savedRecoveryKey() else { return nil }

        do {
            let data = try await backend.login(recoveryKey: key)
            let user = try BloomRootJSON.makeDecoder().decode(User.self, from: data)
            setupSession(user: user)
            return user
        } catch {
            Logger.bloom.error("login failed: \(error, privacy: .public)")
            return nil
        }
    }

    func checkSession() -> Bool {
        backend.savedRecoveryKey() != nil
    }

    func recoveryPhrase() -> String? {
        backend.recoveryPhrase()
    }

    func searchUsers(_ query: String) async throws -> [User] {
        let payload = try await backend.searchUsers(query: query)
        return try BloomRootJSON.makeDecoder().decode([User].self, from: payload)
    }

    func user(id: String) async -> User? {
        do {
            let payload = try await backend.user(id: id)
            return try BloomRootJSON.makeDecoder().decode(User.self, from: payload)
        } catch {
            Logger.bloom.error("user load failed: \(error, privacy: .public)")
            return nil
        }
    }

    func openChat(with user: User) async -> Int? {
        if let existing = conversations.first(where: { $0.recipient?.id == user.id }) {
            return existing.id
        }
        if let pending = pendingChats.values.first(where: { $0.recipient?.id == user.id }) {
            return pending.id
        }

        let tempID = nextPendingChatID
        nextPendingChatID -= 1
        let rawChat = RawChat(
            id: tempID,
            members: [user],
            handshake: nil,
            title: nil,
            type: "direct",
            createdAt: .now
        )
        let chat = ChatResponse(rawChat: rawChat, me: currentUser, recipient: user)
        pendingChats[tempID] = chat
        return tempID
    }

    func activateMessagesStore(_ store: MessagesStore) {
        activeMessagesStore = store
    }

    func deactivateMessagesStore(_ store: MessagesStore) {
        if activeMessagesStore === store {
            activeMessagesStore = nil
        }
    }

    private func handleIncomingMessage(_ message: DecryptedMessageWithReply) {
        guard let chatID = message.chatId else { return }

        if let index = conversations.firstIndex(where: { $0.id == chatID }) {
            conversations[index].lastMessage = message
            let chat = conversations.remove(at: index)
            conversations.insert(chat, at: 0)
        }

        if activeMessagesStore?.chatID == chatID {
            activeMessagesStore?.receive(message)
        }
    }

    func makeMessagesStore(chatID: Int) -> MessagesStore {
        let chat = conversations.first { $0.id == chatID } ?? pendingChats[chatID]
        return MessagesStore(
            chatID: chatID,
            chat: chat,
            pendingRecipient: chatID < 0 ? chat?.recipient : nil,
            backend: backend,
            currentUserID: currentUser?.id ?? "",
            onChatCreated: { [weak self] oldID, created in
                guard let self else { return }
                pendingChats.removeValue(forKey: oldID)
                if !conversations.contains(where: { $0.id == created.id }) {
                    conversations.insert(created, at: 0)
                }
            },
            onMessageSent: { [weak self] chatID, message in
                guard let self,
                      let index = conversations.firstIndex(where: { $0.id == chatID })
                else {
                    return
                }

                conversations[index].lastMessage = message
                let chat = conversations.remove(at: index)
                conversations.insert(chat, at: 0)
            }
        )
    }

    func logout() {
        stopSyncingChats()
        backend.stopUserUpdates()
        backend.clearCredentials()
        conversations = []
        currentUser = nil
        hasChatListError = false
        nextPendingChatID = -1
        pendingChats = [:]
    }

    private func setupSession(user: User) {
        currentUser = user
        backend.startUserUpdates()
        startSyncingChats()
    }

    private func startSyncingChats() {
        hasLoadedChats = false
        hasChatListError = false
        backend.onChatsUpdate = { [weak self] data in
            self?.parseAndSetChats(data)
        }
        backend.startSync()
        isConnected = backend.isConnected
    }

    private func stopSyncingChats() {
        backend.stopSync()
        backend.onChatsUpdate = nil
        isConnected = false
    }

    private func parseAndSetChats(_ data: Data) {
        Task { @MainActor in
            // Demo hold: keeps the skeleton on screen long enough to read.
            try? await Task.sleep(for: .milliseconds(1000))
            applyChats(data)
        }
    }

    private func applyChats(_ data: Data) {
        defer { hasLoadedChats = true }

        do {
            let chats = try BloomRootJSON.makeDecoder().decode([ChatResponse].self, from: data)
            conversations = chats.sorted { lhs, rhs in
                let lhsDate = lhs.lastMessage?.date ?? lhs.createdAt
                let rhsDate = rhs.lastMessage?.date ?? rhs.createdAt
                if lhsDate != rhsDate {
                    return lhsDate > rhsDate
                }
                return lhs.id > rhs.id
            }
            hasChatListError = false
        } catch {
            hasChatListError = true
            Logger.bloom.error("chat list decode failed: \(error, privacy: .public)")
        }
    }
}
