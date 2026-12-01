import Foundation

struct KeysRequest: Codable, Hashable, Sendable {
    var authLookupId: String
    var identityKeys: IdentityKeysRequest
    var encryptedMasterKey: EncryptedKey

    enum CodingKeys: String, CodingKey {
        case authLookupId = "auth_lookup_id"
        case identityKeys = "identity_keys"
        case encryptedMasterKey = "encrypted_master_key"
    }
}
