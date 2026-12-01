import Foundation

struct User: Codable, Identifiable, Hashable, Sendable {
    var id: String
    var username: String
    var displayName: String?
    var description: String?
    var mlKem768PublicKey: String
    var x448PublicKey: String
    var ed448PublicKey: String
    var date: Date

    enum CodingKeys: String, CodingKey {
        case id
        case username
        case displayName = "display_name"
        case description
        case mlKem768PublicKey = "ml_kem768_public_key"
        case x448PublicKey = "x448_public_key"
        case ed448PublicKey = "ed448_public_key"
        case date
    }
}
