import Foundation

struct DecryptedMessageWithReply: Codable, Identifiable, Hashable, Sendable {
    var message: DecryptedMessage
    var replyTo: DecryptedMessage?

    var id: Int {
        message.id
    }

    var chatId: Int? {
        message.chatId
    }

    var clientMessageId: String? {
        message.clientMessageId
    }

    var content: String {
        message.content
    }

    var authorId: String {
        message.authorId
    }

    var timestamp: Int64 {
        message.timestamp
    }

    var createdAt: Date {
        message.createdAt
    }

    var date: Date {
        message.date
    }

    enum CodingKeys: String, CodingKey {
        case replyTo = "reply_to"
    }

    init(message: DecryptedMessage, replyTo: DecryptedMessage? = nil) {
        self.message = message
        self.replyTo = replyTo
    }

    init(from decoder: Decoder) throws {
        message = try DecryptedMessage(from: decoder)
        let container = try decoder.container(keyedBy: CodingKeys.self)
        replyTo = try container.decodeIfPresent(DecryptedMessage.self, forKey: .replyTo)
    }

    func encode(to encoder: Encoder) throws {
        try message.encode(to: encoder)
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(replyTo, forKey: .replyTo)
    }
}
