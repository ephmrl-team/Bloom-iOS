import Foundation

nonisolated struct EncryptedSyncKey: Codable, Hashable, Sendable {
    var ciphertext: String
    var nonce: String
}
