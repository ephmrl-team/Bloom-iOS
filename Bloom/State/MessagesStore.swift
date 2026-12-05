//
//  MessagesStore.swift
//  Bloom
//

import DequeModule
import Foundation
import Observation
import OSLog

nonisolated struct MessageItem: Identifiable, Hashable, Sendable {
    let id: Int
    let clientMessageId: String?
    let content: String
    let date: String
    let sentAt: Date
    let me: Bool
    let renderID: UUID
    let isOnlyEmojis: Bool
    let isSingleEmoji: Bool
    let emojiSize: CGFloat
    /// When the other side read this message; nil until the server reports it.
    let seenAt: Date?
    /// A local placeholder bubble for the peer's typing state, never persisted.
    let isTyping: Bool

    init(
        id: Int,
        clientMessageId: String? = nil,
        content: String,
        date: String,
        sentAt: Date = .now,
        me: Bool,
        renderID: UUID = UUID(),
        seenAt: Date? = nil,
        isTyping: Bool = false
    ) {
        self.id = id
        self.clientMessageId = clientMessageId
        self.content = content
        self.date = date
        self.sentAt = sentAt
        self.me = me
        self.renderID = renderID
        self.seenAt = seenAt
        self.isTyping = isTyping
        isOnlyEmojis = content.isOnlyEmojis
        let count = content.count
        isSingleEmoji = count == 1 && isOnlyEmojis
        switch count {
        case 0: emojiSize = 0
        case 1: emojiSize = 120
        case 2: emojiSize = 80
        default: emojiSize = max(32, 120 / (CGFloat(count) * 0.75))
        }
    }
}

@Observable
@MainActor
final class MessagesStore {
    private(set) var data: Deque<MessageItem> = []
    /// `data` grouped for the list. Rebuilt on every change, so the view never groups in its body.
    private(set) var rows: [MessageRow] = []
    private(set) var appearingMessageIDs: Set<UUID> = []
    var isLoading = false
    var isLoadingOlder = false
    var isSyncing = false
    var loadFailed = false
    var hasMore = false
    var lastSeenId = 0

    var chatID: Int
    var chat: ChatResponse?
    let backend: (any BloomAPI)?
    let currentUserID: String
    var pendingRecipient: User?
    let onChatCreated: (@MainActor (Int, ChatResponse) -> Void)?
    let onMessageSent: (@MainActor (Int, DecryptedMessageWithReply) -> Void)?
    /// Pending rows count down from -1, so no scan of `data` is needed per send.
    var nextPendingID = -1
    var pendingSeenIDs: Set<Int> = []
    var sentSeenIDs: Set<Int> = []
    var seenFlushTask: Task<Void, Never>?
    var peerIsTyping = false
    var typingRenderID: UUID?
    var typingRemovalTask: Task<Void, Never>?
    static let typingItemID = Int.min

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

    func receive(_ message: DecryptedMessageWithReply) {
        guard message.chatId == chatID else { return }
        if resolveOwnEcho(message) {
            return
        }
        guard !data.contains(where: { $0.id == message.id }) else { return }
        if morphTyping(into: message) {
            return
        }

        appendItem(MessageItem(message, currentUserID: currentUserID))
        noteSeen(message)
        markIncomingAsSeen()
    }

    private func resolveOwnEcho(_ message: DecryptedMessageWithReply) -> Bool {
        guard message.authorId == currentUserID,
              let clientMessageId = message.clientMessageId,
              let index = data.firstIndex(where: {
                  $0.clientMessageId == clientMessageId && $0.id < 0
              })
        else { return false }
        // Keep the pending bubble's identity: replacing it in place keeps the cell that is
        // already playing the send reveal, and the appearing flag must survive the echo.
        let renderID = data[index].renderID
        replaceItem(at: index, with: MessageItem(message, currentUserID: currentUserID, renderID: renderID))
        noteSeen(message)
        markIncomingAsSeen()
        return true
    }

    /// The peer sent while their typing bubble was on screen: keep that bubble's identity and
    /// let the cell morph its content into the message instead of deleting and inserting.
    private func morphTyping(into message: DecryptedMessageWithReply) -> Bool {
        guard message.authorId != currentUserID,
              let index = data.firstIndex(where: { $0.isTyping })
        else { return false }
        let renderID = data[index].renderID
        typingRemovalTask?.cancel()
        typingRemovalTask = nil
        peerIsTyping = false
        typingRenderID = nil
        clearAppearing(renderID)
        replaceItem(at: index, with: MessageItem(message, currentUserID: currentUserID, renderID: renderID))
        noteSeen(message)
        markIncomingAsSeen()
        return true
    }

    func didShowMessage(_ id: UUID) {
        appearingMessageIDs.remove(id)
    }

    func markAppearing(_ id: UUID) {
        appearingMessageIDs.insert(id)
    }

    func clearAppearing(_ id: UUID) {
        appearingMessageIDs.remove(id)
    }

    // MARK: - Data mutations

    func replaceAll(_ items: [MessageItem]) {
        data = Deque(items)
        rebuildRows()
    }

    func appendItem(_ item: MessageItem) {
        // The typing bubble stays under a message sent while the peer is typing.
        if !item.isTyping, data.last?.isTyping == true {
            data.insert(item, at: data.count - 1)
            rebuildRows()
            return
        }
        data.append(item)
        MessageGrouping.append(item, to: &rows)
    }

    func prependItems(_ items: [MessageItem]) {
        data.prepend(contentsOf: items)
        MessageGrouping.prepend(items, to: &rows)
    }

    func removeItem(at index: Int) {
        data.remove(at: index)
        rebuildRows()
    }

    func removeItems(where predicate: (MessageItem) -> Bool) {
        data.removeAll(where: predicate)
        rebuildRows()
    }

    func replaceItem(at index: Int, with item: MessageItem) {
        let old = data[index]
        data[index] = item
        // shortcut: pending→confirmed keeps the day and author, so its group edges do not move.
        guard old.me == item.me,
              Calendar.current.isDate(old.sentAt, inSameDayAs: item.sentAt),
              let rowIndex = rows.firstIndex(where: { $0.id == .message(old.renderID) }),
              case let .message(_, isGroupStart, isGroupEnd) = rows[rowIndex]
        else {
            rebuildRows()
            return
        }
        rows[rowIndex] = .message(item: item, isGroupStart: isGroupStart, isGroupEnd: isGroupEnd)
    }

    func rebuildRows() {
        rows = MessageGrouping.rows(from: data)
    }

    nonisolated static func formatted(_ date: Date) -> String {
        date.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
    }
}

extension MessageItem {
    init(_ message: DecryptedMessageWithReply, currentUserID: String, renderID: UUID = UUID()) {
        self.init(
            id: message.id,
            clientMessageId: message.clientMessageId,
            content: message.content,
            date: MessagesStore.formatted(message.date),
            sentAt: message.date,
            me: message.authorId == currentUserID,
            renderID: renderID,
            seenAt: message.seen
        )
    }
}
