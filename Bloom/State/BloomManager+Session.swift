import Foundation
import OSLog

@MainActor
extension BloomManager {
    func logout() async {
        await unregisterPushToken()

        stopSyncingChats()
        backend.stopUserUpdates()
        backend.clearCredentials()
        conversations = []
        currentUser = nil
        hasChatListError = false
        nextPendingChatID = -1
        pendingChats = [:]
        hasRestoredSession = false
        hasLoadedChats = false
        activeMessagesStore = nil
        lastMessagesStore = nil
        FingerprintTrustStore.shared.clearAll()
    }

    func resetSavedRecoveryKey() {
        backend.clearRecoveryKey()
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
            let user = try await BloomRootJSON.decode(User.self, from: result.userJSON)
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
            let user = try await BloomRootJSON.decode(User.self, from: data)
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
        try await backend.searchUsers(query: query)
    }

    func user(id: String) async -> User? {
        do {
            return try await backend.user(id: id)
        } catch {
            Logger.bloom.error("user load failed: \(error, privacy: .public)")
            return nil
        }
    }

    func freshUser(id: String) async -> User? {
        do {
            return try await backend.freshUser(id: id)
        } catch {
            Logger.bloom.error("fresh user load failed: \(error, privacy: .public)")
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
            createdAt: .now, isMuted: nil
        )
        let chat = ChatResponse(rawChat: rawChat, me: currentUser, recipient: user)
        pendingChats[tempID] = chat
        return tempID
    }
}
