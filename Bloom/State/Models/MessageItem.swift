//
//  MessageItem.swift
//  Bloom
//

import Foundation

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
    /// The message this one answers, as the server reports it.
    let replyToID: Int?
    /// The quoted text, kept locally so the quote renders before the parent is loaded.
    let replyPreview: String?
    /// The root of the flat thread this message belongs to; nil for a root itself.
    let threadRootID: Int?
    /// How many replies the server says the whole thread has, including ones not loaded here.
    let threadReplyCount: Int?

    /// The id that identifies the thread in the UI: the root for a reply, the message itself for a root.
    var threadID: Int {
        threadRootID ?? id
    }

    /// Old rows can predate `thread_root_id`; their reply chain still identifies the flat thread.
    func withThreadRootID(_ root: Int) -> MessageItem {
        MessageItem(
            id: id,
            clientMessageId: clientMessageId,
            content: content,
            date: date,
            sentAt: sentAt,
            me: me,
            renderID: renderID,
            seenAt: seenAt,
            isTyping: isTyping,
            replyToID: replyToID,
            replyPreview: replyPreview,
            threadRootID: root,
            threadReplyCount: threadReplyCount
        )
    }

    init(
        id: Int,
        clientMessageId: String? = nil,
        content: String,
        date: String,
        sentAt: Date = .now,
        me: Bool,
        renderID: UUID = UUID(),
        seenAt: Date? = nil,
        isTyping: Bool = false,
        replyToID: Int? = nil,
        replyPreview: String? = nil,
        threadRootID: Int? = nil,
        threadReplyCount: Int? = nil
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
        self.replyToID = replyToID
        self.replyPreview = replyPreview
        self.threadRootID = threadRootID
        self.threadReplyCount = threadReplyCount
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

extension MessageItem {
    /// `fallback` keeps the locally quoted text when the server echo omits `reply_to`.
    init(
        _ message: DecryptedMessageWithReply,
        currentUserID: String,
        renderID: UUID = UUID(),
        fallbackReplyToID: Int? = nil,
        fallbackReplyPreview: String? = nil,
        fallbackThreadRootID: Int? = nil
    ) {
        self.init(
            id: message.id,
            clientMessageId: message.clientMessageId,
            content: message.content,
            date: MessagesStore.formatted(message.date),
            sentAt: message.date,
            me: message.authorId == currentUserID,
            renderID: renderID,
            seenAt: message.seen,
            replyToID: message.replyTo?.id ?? fallbackReplyToID,
            replyPreview: message.replyTo?.content ?? fallbackReplyPreview,
            // The server's thread_root_id is authoritative. A pending send already knows the
            // root, so keep it before guessing from the quoted message: for a reply to a reply,
            // replyTo.id is not the root and would push the message out of the open thread.
            threadRootID: message.threadRootId
                ?? message.replyTo?.threadRootId
                ?? fallbackThreadRootID
                ?? message.replyTo?.id,
            threadReplyCount: message.thread?.replyCount
        )
    }
}
