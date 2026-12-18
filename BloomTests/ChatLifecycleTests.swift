//
//  ChatLifecycleTests.swift
//  Bloom
//

@testable import Bloom
import Testing

@Suite("Chat lifecycle")
struct ChatLifecycleTests {
    @Test("Reuses the store across appearances and ignores duplicate appearance")
    func reusesStore() {
        let api = FakeAPI()
        api.syncResult = .success([])
        api.messagesResult = .success([])
        let manager = BloomManager(backend: api)
        let lifecycle = ChatLifecycle()

        lifecycle.appear(chatID: 1, manager: manager)
        let store = lifecycle.store
        #expect(store != nil)
        #expect(lifecycle.state == .loading)

        lifecycle.appear(chatID: 1, manager: manager)
        #expect(lifecycle.store === store)
        #expect(lifecycle.state == .loading)

        lifecycle.disappear(manager: manager, fallbackChatID: 1)
        #expect(lifecycle.state == .hidden)

        lifecycle.appear(chatID: 1, manager: manager)
        #expect(lifecycle.store === store)
        #expect(lifecycle.state == .active)
        lifecycle.disappear(manager: manager, fallbackChatID: 1)
    }
}
