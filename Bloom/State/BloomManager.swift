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
    var hasRestoredSession = false
    var hasLoadedChats = false
    var hasChatListError = false
    var isPinLimitReached = false
    private(set) var isConnected = false
    var typingChatIDs: Set<Int> = []

    @ObservationIgnored let backend: any BloomAPI
    @ObservationIgnored var typingExpiryTasks: [Int: Task<Void, Never>] = [:]
    @ObservationIgnored weak var activeMessagesStore: MessagesStore?
    /// Kept after the chat closes so the profile can estimate the export size.
    @ObservationIgnored weak var lastMessagesStore: MessagesStore?
    @ObservationIgnored nonisolated(unsafe) var pushTokenObserver: NSObjectProtocol?
    @ObservationIgnored private var chatsDecodeGeneration = 0
    var nextPendingChatID = -1
    var pendingChats: [Int: ChatResponse] = [:]

    var recoveryKeySaveFailed: Bool {
        backend.recoveryKeySaveFailed
    }

    func acknowledgeRecoveryKeySaveFailure() {
        backend.clearRecoveryKeySaveFailure()
    }

    func bloomRootMemory() async -> BloomRootMemory {
        await backend.bloomRootMemory()
    }

    func bloomRootLogURL() -> URL? {
        backend.bloomRootLogURL()
    }

    func freeMemory() {
        backend.freeMemory()
    }

    init(backend: any BloomAPI) {
        self.backend = backend
        isConnected = backend.isConnected

        backend.onUserUpdate = { [weak self] user in self?.currentUser = user }

        backend.onConnectionUpdate = { [weak self] connected in
            guard let self else { return }
            let wasConnected = isConnected
            isConnected = connected
            if !connected {
                clearTyping()
            }

            if connected, !wasConnected {
                registerPushTokenIfPossible()
                if let store = activeMessagesStore {
                    Task { await store.sync() }
                }
            }
        }

        backend.onMessageUpdate = { [weak self] message in self?.handleIncomingMessage(message) }
        backend.onMessagesSeen = { [weak self] event in self?.handleMessagesSeen(event) }
        backend.onTypingUpdate = { [weak self] event in self?.handleTypingUpdate(event) }

        observePushTokenChanges()

        Task { await start() }
    }

    deinit {
        if let pushTokenObserver {
            NotificationCenter.default.removeObserver(pushTokenObserver)
        }
    }

    func start() async {
        startup = .starting
        startupError = nil
        do {
            try await backend.initialize()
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
            let user = try await BloomRootJSON.decode(User.self, from: data)
            hasRestoredSession = true
            setupSession(user: user)
        } catch {
            Logger.bloom.error("restored session decode failed: \(error, privacy: .public)")
        }
    }

    func setupSession(user: User) {
        currentUser = user
        backend.startUserUpdates()
        startSyncingChats()
        registerPushTokenIfPossible()
    }

    private func startSyncingChats() {
        hasLoadedChats = false
        hasChatListError = false
        clearTyping()
        backend.onChatsUpdate = { [weak self] data in
            self?.parseAndSetChats(data)
        }
        backend.startSync()
        isConnected = backend.isConnected
    }

    func stopSyncingChats() {
        backend.stopSync()
        backend.onChatsUpdate = nil
        isConnected = false
        clearTyping()
    }

    private func parseAndSetChats(_ data: Data) {
        applyChats(data)
    }

    private func applyChats(_ data: Data) {
        chatsDecodeGeneration &+= 1
        let generation = chatsDecodeGeneration
        Task { [weak self] in
            do {
                let chats = try await BloomRootJSON.decode([ChatResponse].self, from: data)
                guard let self, chatsDecodeGeneration == generation else { return }
                conversations = ChatOrdering.sorted(chats)
                hasChatListError = false
                hasLoadedChats = true
            } catch {
                guard let self, chatsDecodeGeneration == generation else { return }
                hasChatListError = true
                hasLoadedChats = true
                Logger.bloom.error("chat list decode failed: \(error, privacy: .public)")
            }
        }
    }
}
