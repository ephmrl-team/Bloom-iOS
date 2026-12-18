import Foundation

nonisolated struct EditUserResponse: Codable, Hashable, Sendable {
    var success: Bool
    var user: User
}
