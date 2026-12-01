import Foundation
import Security

enum BloomRootStorage {
    private static let keychainService = "pw.bloomapp.auth"
    private static let databaseKeyAccount = "db_encryption_key"
    private static let databaseKeyLength = 32

    static func databaseDirectory() throws -> String {
        guard let directory = FileManager.default.urls(
            for: .documentDirectory,
            in: .userDomainMask
        ).first else {
            throw BloomRootError.missingStorage
        }
        return directory.path
    }

    static func databaseKey() throws -> Data {
        if let stored = KeychainHelper.shared.read(
            service: keychainService,
            account: databaseKeyAccount
        ) {
            guard let data = Data(base64Encoded: stored), data.count == databaseKeyLength else {
                throw BloomRootError.databaseKeyUnavailable
            }
            return data
        }

        var bytes = [UInt8](repeating: 0, count: databaseKeyLength)
        let status = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        guard status == errSecSuccess else {
            throw BloomRootError.databaseKeyUnavailable
        }

        let key = Data(bytes)
        do {
            try KeychainHelper.shared.save(
                key.base64EncodedString(),
                service: keychainService,
                account: databaseKeyAccount
            )
        } catch {
            throw BloomRootError.databaseKeyUnavailable
        }
        return key
    }
}
