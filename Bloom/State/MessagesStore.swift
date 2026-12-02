//
//  MessagesStore.swift
//  Bloom
//

import DequeModule
import Foundation
import Observation
import OSLog

struct MessageItem: Identifiable, Hashable, Sendable {
    let id: Int
    let clientMessageId: String?
    let content: String
    let date: String
    let sentAt: Date
    let me: Bool
    let renderID: UUID

    init(
        id: Int,
        clientMessageId: String? = nil,
        content: String,
        date: String,
        sentAt: Date = .now,
        me: Bool,
        renderID: UUID = UUID()
    ) {
        self.id = id
        self.clientMessageId = clientMessageId
        self.content = content
        self.date = date
        self.sentAt = sentAt
        self.me = me
        self.renderID = renderID
    }
}

@Observable
@MainActor
final class MessagesStore {
    private(set) var data: Deque<MessageItem> = []
    private(set) var appearingMessageIDs: Set<UUID> = []
    private(set) var isLoading = false
    private(set) var isLoadingOlder = false
    private(set) var isSyncing = false
    private(set) var loadFailed = false
    private(set) var hasMore = false
    var lastSeenId: Int = 0

    private(set) var chatID: Int
    private(set) var chat: ChatResponse?
    private let backend: (any BloomAPI)?
    private let currentUserID: String
    private var pendingRecipient: User?
    private let onChatCreated: (@MainActor (Int, ChatResponse) -> Void)?
    private let onMessageSent: (@MainActor (Int, DecryptedMessageWithReply) -> Void)?
    /// Pending rows count down from -1, so no scan of `data` is needed per send.
    private var nextPendingID = -1
    private var pendingSeenIDs: Set<Int> = []
    private var sentSeenIDs: Set<Int> = []
    private var seenFlushTask: Task<Void, Never>?

    init(
        chatID: Int,
        chat: ChatResponse? = nil,
        pendingRecipient: User? = nil,
        backend: any BloomAPI,
        currentUserID: String,
        onChatCreated: (@MainActor (Int, ChatResponse) -> Void)? = nil,
        onMessageSent: (@MainActor (Int, DecryptedMessageWithReply) -> Void)? = nil
    ) {
        self.chatID = chatID
        self.chat = chat
        self.pendingRecipient = pendingRecipient
        self.backend = backend
        self.currentUserID = currentUserID
        self.onChatCreated = onChatCreated
        self.onMessageSent = onMessageSent
    }

    /// Empty store for previews.
    init() {
        chatID = 0
        chat = nil
        pendingRecipient = nil
        backend = nil
        currentUserID = ""
        onChatCreated = nil
        onMessageSent = nil
    }

    func load() async {
        guard chatID >= 0, let backend else { return }

        isLoading = true
        loadFailed = false
        hasMore = false
        defer { isLoading = false }

        do {
            let payload = try await backend.messages(chatID: chatID, beforeID: 0, sourceType: "storage")
            let messages = try decodeMessages(payload)
            if !messages.isEmpty {
                replaceData(with: messages)
            }
        } catch {
            Logger.bloom.error("cached messages load failed: \(error, privacy: .public)")
        }

        do {
            let payload = try await backend.messages(chatID: chatID, beforeID: 0, sourceType: "auto")
            let messages = try decodeMessages(payload)
            replaceData(with: messages)
            hasMore = messages.count >= 20
        } catch {
            if data.isEmpty {
                loadFailed = true
            }
            Logger.bloom.error("messages load failed: \(error, privacy: .public)")
        }

        let newestID = data.map(\.id).filter { $0 > 0 }.max() ?? 0
        guard newestID > 0 else { return }

        do {
            let payload = try await backend.syncMessages(chatID: chatID, afterID: newestID)
            mergeData(with: try decodeMessages(payload))
        } catch {
            Logger.bloom.error("messages sync failed: \(error, privacy: .public)")
        }

        markIncomingAsSeen()
    }

    private func decodeMessages(_ payload: Data) throws -> [DecryptedMessageWithReply] {
        try BloomRootJSON.makeDecoder().decode([DecryptedMessageWithReply].self, from: payload)
    }

    private func replaceData(with messages: [DecryptedMessageWithReply]) {
        var renderIDs: [Int: UUID] = [:]
        for item in data where item.id > 0 {
            renderIDs[item.id] = item.renderID
        }

        let pending = data.filter { $0.id < 0 }
        let confirmed = messages
            .sorted { $0.id < $1.id }
            .map { message in
                MessageItem(
                    message,
                    currentUserID: currentUserID,
                    renderID: renderIDs[message.id] ?? UUID()
                )
            }
        data = Deque(confirmed + pending)
    }

    private func mergeData(with messages: [DecryptedMessageWithReply]) {
        guard !messages.isEmpty else { return }

        var items = Array(data)
        for message in messages.sorted(by: { $0.id < $1.id }) {
            if let index = items.firstIndex(where: { $0.id == message.id }) {
                items[index] = MessageItem(
                    message,
                    currentUserID: currentUserID,
                    renderID: items[index].renderID
                )
            } else {
                items.append(MessageItem(message, currentUserID: currentUserID))
            }
        }

        let pending = items.filter { $0.id < 0 }
        let confirmed = items.filter { $0.id >= 0 }.sorted { $0.id < $1.id }
        data = Deque(confirmed + pending)
    }

    func sync() async {
        guard let backend, chatID > 0, !isLoading, !isLoadingOlder, !isSyncing else { return }

        let newestID = data.map(\.id).filter { $0 > 0 }.max() ?? 0
        guard newestID > 0 else { return }

        isSyncing = true
        defer { isSyncing = false }

        do {
            let payload = try await backend.syncMessages(chatID: chatID, afterID: newestID)
            let messages = try decodeMessages(payload)
            guard !messages.isEmpty else { return }

            let existing = Set(data.map(\.id))
            mergeData(with: messages)
            markIncomingAsSeen()

            if let lastNew = messages.filter({ !existing.contains($0.id) }).max(by: { $0.id < $1.id }) {
                onMessageSent?(chatID, lastNew)
            }
        } catch {
            Logger.bloom.error("messages sync failed: \(error, privacy: .public)")
        }
    }

    func loadOlder() async {
        guard let backend, chatID >= 0, !isLoading, !isLoadingOlder, hasMore,
              let oldestID = data.first?.id, oldestID > 0
        else {
            return
        }

        isLoadingOlder = true
        defer { isLoadingOlder = false }

        do {
            let payload = try await backend.messages(chatID: chatID, beforeID: oldestID, sourceType: "auto")
            let messages = try decodeMessages(payload)
            let existing = Set(data.map(\.id))
            let older = messages
                .filter { !existing.contains($0.id) }
                .sorted { $0.id < $1.id }
            if messages.count < 20 || older.isEmpty {
                hasMore = false
            }
            guard !older.isEmpty else { return }
            data.prepend(contentsOf: older.map { MessageItem($0, currentUserID: currentUserID) })
            markIncomingAsSeen()
        } catch {
            Logger.bloom.error("older messages load failed: \(error, privacy: .public)")
        }
    }

    func receive(_ message: DecryptedMessageWithReply) {
        guard message.chatId == chatID else { return }

        if message.authorId == currentUserID,
           let clientMessageId = message.clientMessageId,
           let index = data.firstIndex(where: {
               $0.clientMessageId == clientMessageId && $0.id < 0
           })
        {
            appearingMessageIDs.remove(data[index].renderID)
            data.remove(at: index)
        }

        guard !data.contains(where: { $0.id == message.id }) else { return }

        data.append(MessageItem(message, currentUserID: currentUserID))
        markIncomingAsSeen()
    }

    func send(_ text: String) {
        let body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !body.isEmpty, let backend else { return }

        let pendingID = nextPendingID
        nextPendingID -= 1
        let clientMessageID = UUID().uuidString
        let item = MessageItem(
            id: pendingID,
            clientMessageId: clientMessageID,
            content: body,
            date: Self.formatted(.now),
            me: true
        )
        appearingMessageIDs.insert(item.renderID)
        data.append(item)

        Task {
            await deliver(
                item,
                pendingID: pendingID,
                clientMessageID: clientMessageID,
                body: body,
                backend: backend
            )
        }
    }

    private func deliver(
        _ item: MessageItem,
        pendingID: Int,
        clientMessageID: String,
        body: String,
        backend: any BloomAPI
    ) async {
        do {
            if chatID < 0, let recipient = pendingRecipient {
                let payload = try await backend.createChat(with: recipient)
                let created = try BloomRootJSON.makeDecoder().decode(ChatResponse.self, from: payload)
                let oldID = chatID
                chatID = created.id
                chat = created
                pendingRecipient = nil
                onChatCreated?(oldID, created)
            }

            let payload = try await backend.sendMessage(
                chatID: chatID,
                content: body,
                clientMessageID: clientMessageID
            )
            let message = try BloomRootJSON.makeDecoder().decode(
                DecryptedMessageWithReply.self,
                from: payload
            )
            let existingIndex = data.firstIndex(where: { $0.id == message.id })
            if let index = data.firstIndex(where: { $0.id == pendingID }) {
                if existingIndex == nil {
                    let item = MessageItem(
                        message,
                        currentUserID: currentUserID,
                        renderID: data[index].renderID
                    )
                    data[index] = item
                } else {
                    appearingMessageIDs.remove(item.renderID)
                    data.remove(at: index)
                }
            }
            onMessageSent?(chatID, message)
        } catch {
            appearingMessageIDs.remove(item.renderID)
            data.removeAll { $0.id == pendingID }
            Logger.bloom.error("message send failed: \(error, privacy: .public)")
        }
    }

    func didShowMessage(_ id: UUID) {
        appearingMessageIDs.remove(id)
    }

    private func markIncomingAsSeen() {
        guard chatID > 0,
              let lastIncomingID = data.reversed().first(where: { !$0.me && $0.id > 0 })?.id,
              !sentSeenIDs.contains(lastIncomingID)
        else {
            return
        }

        pendingSeenIDs.removeAll()
        pendingSeenIDs.insert(lastIncomingID)
        scheduleSeenFlush()
    }

    private func scheduleSeenFlush() {
        seenFlushTask?.cancel()
        seenFlushTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            await self?.flushSeen()
        }
    }

    private func flushSeen() async {
        guard let backend, !pendingSeenIDs.isEmpty else { return }

        let ids = pendingSeenIDs.sorted()
        pendingSeenIDs.removeAll()
        sentSeenIDs.formUnion(ids)

        do {
            try await backend.markMessagesSeen(chatID: chatID, messageIDs: ids)
        } catch {
            sentSeenIDs.subtract(ids)
            pendingSeenIDs.formUnion(ids)
            Logger.bloom.error("mark messages seen failed: \(error, privacy: .public)")
        }
    }

    fileprivate nonisolated static func formatted(_ date: Date) -> String {
        date.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
    }
}

private extension MessageItem {
    init(_ message: DecryptedMessageWithReply, currentUserID: String, renderID: UUID = UUID()) {
        self.init(
            id: message.id,
            clientMessageId: message.clientMessageId,
            content: message.content,
            date: MessagesStore.formatted(message.date),
            sentAt: message.date,
            me: message.authorId == currentUserID,
            renderID: renderID
        )
    }
}
