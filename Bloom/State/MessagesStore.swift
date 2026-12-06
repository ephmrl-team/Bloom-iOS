//
//  MessagesStore.swift
//  Bloom
//

import DequeModule
import Foundation
import Observation
import OSLog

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
    /// The message the composer is answering; cleared on send or cancel.
    var replyTarget: MessageItem?
    /// The root of the thread currently open over the feed; nil while the feed is showing.
    var threadRootID: Int?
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
        // Match by client id alone: the pending row is ours, and a server echo carrying its
        // client id is that same send even if the author id is missing or mapped differently.
        guard let clientMessageId = message.clientMessageId,
              let index = data.firstIndex(where: {
                  $0.clientMessageId == clientMessageId && $0.id < 0
              })
        else { return false }
        // Keep the pending bubble's identity: replacing it in place keeps the cell that is
        // already playing the send reveal, and the appearing flag must survive the echo.
        let renderID = data[index].renderID
        let pending = data[index]
        replaceItem(
            at: index,
            with: MessageItem(
                message,
                currentUserID: currentUserID,
                renderID: renderID,
                fallbackReplyToID: pending.replyToID,
                fallbackReplyPreview: pending.replyPreview,
                fallbackThreadRootID: pending.threadRootID
            )
        )
        noteSeen(message)
        markIncomingAsSeen()
        return true
    }

    func beginReply(_ item: MessageItem) {
        replyTarget = item
    }

    func cancelReply() {
        replyTarget = nil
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
        rebuildRows()
    }

    func prependItems(_ items: [MessageItem]) {
        data.prepend(contentsOf: items)
        rebuildRows()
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
        resolveThreadRoots()
        rows = MessageGrouping.rows(from: data)
    }

    /// The server stores threads flat, but older rows may not carry `thread_root_id`.
    /// Walk their `reply_to` chain to the loaded root so replying joins the real thread.
    private func resolveThreadRoots() {
        guard data.contains(where: { $0.id > 0 && $0.threadRootID == nil && $0.replyToID != nil }) else { return }
        var byID: [Int: MessageItem] = [:]
        data.lazy.filter { $0.id > 0 }.forEach { byID[$0.id] = $0 }
        var roots: [Int: Int] = [:]
        for index in data.indices where data[index].id > 0 {
            var path = Set<Int>()
            guard let root = threadRoot(for: data[index].id, byID: byID, roots: &roots, path: &path),
                  root != data[index].id, data[index].threadRootID != root else { continue }
            data[index] = data[index].withThreadRootID(root)
        }
    }

    private func threadRoot(
        for id: Int,
        byID: [Int: MessageItem],
        roots: inout [Int: Int],
        path: inout Set<Int>
    ) -> Int? {
        if let cached = roots[id] {
            return cached
        }
        guard let item = byID[id] else { return nil }
        if let root = item.threadRootID {
            roots[id] = root
            return root
        }
        guard let parentID = item.replyToID, parentID != id, path.insert(id).inserted
        else { roots[id] = id; return id }
        guard let root = threadRoot(for: parentID, byID: byID, roots: &roots, path: &path) else { return nil }
        roots[id] = root
        return root
    }

    nonisolated static func formatted(_ date: Date) -> String {
        date.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
    }
}
