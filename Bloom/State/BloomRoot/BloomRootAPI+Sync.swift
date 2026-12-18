@preconcurrency import BloomRoot
import Foundation

@MainActor
extension BloomRootAPI {
    func startUserUpdates() {
        guard userObserver == nil else { return }

        let observer = BloomRootUserObserver { [weak self] user in
            self?.onUserUpdate?(user)
        }
        userObserver = observer
        client.registerUserListener(observer)
    }

    func stopUserUpdates() {
        client.unregisterUserListener()
        userObserver = nil
    }

    func startSync() {
        refreshConnection()
        guard chatsObserver == nil else { return }

        let connection = BloomRootConnectionListener { [weak self] connected in
            guard let self else { return }
            cachedConnected = connected
            onConnectionUpdate?(connected)
            // Connected after a failed first fetch: ask again instead of leaving the list on its skeleton.
            if connected, !hasReceivedChats {
                refreshChats()
            }
        }
        connectionObserver = connection
        client.registerConnectionListener(connection)

        let observer = BloomRootChatsObserver { [weak self] in self?.deliverChats($0) }
        chatsObserver = observer
        client.registerChatsListener(observer)

        let messages = BloomRootMessagesObserver { [weak self] in self?.onMessageUpdate?($0) }
        messagesObserver = messages
        client.registerMessagesListener(messages)

        registerMessagesSeenUpdates()

        let typing = BloomRootTypingObserver { [weak self] in self?.onTypingUpdate?($0) }
        typingObserver = typing
        client.registerTypingListener(typing)

        client.startChatsSync()
        refreshConnection()
        refreshChats()
    }

    private func refreshConnection() {
        Task { [weak self] in
            guard let self else { return }
            let connected = (try? await client.run { $0.isWebSocketConnected() }) ?? false
            cachedConnected = connected
            onConnectionUpdate?(connected)
        }
    }

    func stopSync() {
        client.stopChatsSync()
        hasReceivedChats = false
        client.unregisterChatsListener()
        chatsObserver = nil
        client.unregisterMessagesListener()
        messagesObserver = nil
        client.unregisterMessagesSeenListener()
        messagesSeenObserver = nil
        client.unregisterTypingListener()
        typingObserver = nil
        client.unregisterConnectionListener()
        connectionObserver = nil
        cachedConnected = false
        onConnectionUpdate?(false)
    }

    private func registerMessagesSeenUpdates() {
        let seen = BloomRootMessagesSeenObserver { [weak self] event in
            self?.onMessagesSeen?(event)
        }
        messagesSeenObserver = seen
        client.registerMessagesSeenListener(seen)
    }

    private func deliverChats(_ data: Data) {
        hasReceivedChats = true
        onChatsUpdate?(data)
    }

    private func refreshChats() {
        Task { [weak self] in
            guard let self else { return }

            do {
                let data = try await self.client.getChatsData()
                self.deliverChats(data)
            } catch {
                guard Self.isNotFound(error) else { return }
                self.deliverChats(Data("[]".utf8))
            }
        }
    }
}
