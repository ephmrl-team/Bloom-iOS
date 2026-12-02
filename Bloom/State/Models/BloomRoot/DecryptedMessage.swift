import Foundation

struct DecryptedMessage: Codable, Identifiable, Hashable, Sendable {
    var id: Int
    var chatId: Int?
    var clientMessageId: String?
    var content: String
    var authorId: String
    var timestamp: Int64
    var createdAt: Date

    var date: Date {
        createdAt > .distantPast
            ? createdAt
            : Date(timeIntervalSince1970: TimeInterval(timestamp) / 1000)
    }

    enum CodingKeys: String, CodingKey {
        case id
        case chatId = "chat_id"
        case clientMessageId = "client_message_id"
        case content
        case authorId = "author_id"
        case timestamp
        case createdAt = "created_at"
    }

    init(
        id: Int,
        chatId: Int? = nil,
        clientMessageId: String? = nil,
        content: String,
        authorId: String,
        timestamp: Int64,
        createdAt: Date
    ) {
        self.id = id
        self.chatId = chatId
        self.clientMessageId = clientMessageId
        self.content = content
        self.authorId = authorId
        self.timestamp = timestamp
        self.createdAt = createdAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(Int.self, forKey: .id) ?? 0
        chatId = try container.decodeIfPresent(Int.self, forKey: .chatId)
        clientMessageId = try container.decodeIfPresent(String.self, forKey: .clientMessageId)
        content = try container.decodeIfPresent(String.self, forKey: .content) ?? ""
        authorId = try container.decodeIfPresent(String.self, forKey: .authorId) ?? ""
        timestamp = try container.decodeIfPresent(Int64.self, forKey: .timestamp) ?? 0
        createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? .distantPast
    }
}
