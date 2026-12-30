//
//  ChatLifecycle.swift
//  Bloom
//

import BloomCore
import Observation
import SwiftUI

/// Owns the chat store's visibility and connection lifecycle for one chat screen.
@Observable
@MainActor
final class ChatLifecycle {
    enum State: Equatable {
        case idle
        case loading
        case active
        case background
        case hidden
    }

    private(set) var store: MessagesStore?
    private(set) var state: State = .idle

    @ObservationIgnored private var operation: Task<Void, Never>?

    /// Creates the store on first appearance and starts its initial load.
    func appear(chatID: Int, manager: BloomManager) {
        guard let store else {
            makeStore(chatID: chatID, manager: manager)
            return
        }
        switch state {
        case .loading, .active:
            return
        case .idle, .background, .hidden:
            resume(store, manager: manager)
        }
    }

    private func makeStore(chatID: Int, manager: BloomManager) {
        let store = manager.makeMessagesStore(chatID: chatID)
        self.store = store
        manager.activateMessagesStore(store)
        store.setPeerTyping(manager.isTyping(chatID: store.chatID))
        store.setPeerRecording(manager.isRecording(chatID: store.chatID))
        state = .loading
        run { [weak self] in
            if store.chatID > 0 {
                await manager.openChat(id: store.chatID)
            }
            await store.load()
            guard let self, self.store === store, self.state == .loading else { return }
            self.state = .active
        }
    }

    private func resume(_ store: MessagesStore, manager: BloomManager) {
        manager.activateMessagesStore(store)
        store.setPeerTyping(manager.isTyping(chatID: store.chatID))
        store.setPeerRecording(manager.isRecording(chatID: store.chatID))
        state = .active
        run {
            if store.chatID > 0 {
                await manager.openChat(id: store.chatID)
            }
            if store.data.isEmpty {
                await store.load()
            } else {
                await store.sync()
            }
        }
    }

    func disappear(manager: BloomManager, fallbackChatID: Int) {
        let chatID = store?.chatID ?? fallbackChatID
        operation?.cancel()
        operation = nil
        store?.setPeerTyping(false)
        store?.setPeerRecording(false)
        if let store {
            manager.deactivateMessagesStore(store)
        }
        state = store == nil ? .idle : .hidden
        Task {
            // A replacement chat view may have taken over the same chat before this task runs.
            guard manager.activeMessagesStore?.chatID != chatID else { return }
            await manager.closeChat(id: chatID)
        }
    }

    func chatIDChanged(_ chatID: Int?, manager: BloomManager) {
        guard let chatID, chatID > 0 else { return }
        Task { await manager.openChat(id: chatID) }
    }

    func scenePhaseChanged(_ phase: ScenePhase, manager: BloomManager) {
        guard let store, state != .idle, state != .hidden else { return }
        switch phase {
        case .active:
            guard state == .background else { return }
            state = .active
            run {
                await manager.openChat(id: store.chatID)
                await store.sync()
                await store.retryUnsentMessages()
            }
        case .inactive, .background:
            guard state != .background else { return }
            state = .background
            run { await manager.closeChat(id: store.chatID) }
        @unknown default:
            break
        }
    }

    func networkChanged(isOnline: Bool) {
        guard isOnline, let store, state == .active else { return }
        run {
            await store.sync()
            if store.hasMore {
                await store.loadOlder()
            }
            await store.retryUnsentMessages()
        }
    }

    private func run(_ operation: @escaping @MainActor () async -> Void) {
        self.operation?.cancel()
        self.operation = Task { await operation() }
    }
}
