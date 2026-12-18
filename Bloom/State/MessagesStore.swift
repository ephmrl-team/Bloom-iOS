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
    var data: Deque<MessageItem> = []
    /// `data` grouped for the list. Kept in sync incrementally, so the view never groups in its body.
    var rows: [MessageRow] = []
    var hasMessages = false
    /// Bumped on every row change; `rowUpdates` is nil for a full rebuild.
    var rowsRevision = 0
    var rowUpdates: [MessageRow.Update]?
    var removedRowIDs: [MessageRow.RowID] = []
    var rowsStructureChanged = false
    var rowsTypingMorph = false
    var rowIndexByRenderID: [UUID: Int] = [:]
    var dataIndexByID: [Int: Int] = [:]
    var clientIndexByID: [String: Int] = [:]
    var lastIncomingID = 0
    private(set) var appearingMessageIDs: Set<UUID> = []
    var isLoading = false
    var isLoadingOlder = false
    var isSyncing = false
    var isRetryingUnsent = false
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
    var nextPendingID = -1
    var pendingSeenIDs: Set<Int> = []
    var sentSeenIDs: Set<Int> = []
    var seenFlushTask: Task<Void, Never>?
    var createChatTask: Task<Void, any Error>?
    var peerIsTyping = false
    var typingRenderID: UUID?
    var typingRemovalTask: Task<Void, Never>?
    var replyTarget: MessageItem?
    /// Pending rows whose send has not confirmed; retried when the connection returns.
    var unsentMessageIDs: Set<Int> = []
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
        if let index = dataIndexByID[message.id] {
            replaceItem(at: index, with: data[index].merging(message, currentUserID: currentUserID))
            noteSeen(message)
            markIncomingAsSeen()
            return
        }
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
        guard let clientMessageId = message.clientMessageId, !clientMessageId.isEmpty,
              let index = clientIndexByID[clientMessageId], data[index].id < 0
        else { return false }
        // Keep the pending bubble's identity: replacing it in place keeps the cell that is
        // already playing the send reveal, and the appearing flag must survive the echo.
        let pending = data[index]
        replaceItem(at: index, with: pending.merging(message, currentUserID: currentUserID))
        unsentMessageIDs.remove(pending.id)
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
              let index = dataIndexByID[Self.typingItemID], data[index].isTyping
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
}
