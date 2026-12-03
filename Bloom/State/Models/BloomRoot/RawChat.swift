import Foundation

struct RawChat: Codable, Hashable, Sendable {
    var id: Int
    var members: [User]?
    var handshake: Handshake?
    var title: String?
    var type: String
    var createdAt: Date
    var online: Bool? = nil
    var lastSeenAt: Date? = nil

    enum CodingKeys: String, CodingKey {
        case id
        case members
        case handshake
        case title
        case type
        case createdAt = "created_at"
        case online
        case lastSeenAt = "last_seen_at"
    }
}
