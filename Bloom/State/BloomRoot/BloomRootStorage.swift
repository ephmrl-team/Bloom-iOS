import Foundation
import Security

enum BloomRootStorage {
    private static let keychainService = "pw.bloomapp.auth"
    private static let databaseKeyAccount = "db_encryption_key"
    private static let databaseKeyLength = 32

    static func databaseDirectory() throws -> String {
        guard let base = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first else {
            throw BloomRootError.missingStorage
        }
        let directory = base.appendingPathComponent("BloomRoot", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        // The database is encrypted with a device-only key, so an iCloud backup could never open it.
        var url = directory
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try url.setResourceValues(values)
        return url.path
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

    /// Drops the local database files but keeps the Keychain key. Used when a database written by
    /// an older build cannot be opened: the cache is rebuilt on the next launch.
    static func resetDatabase() throws {
        let directory = try databaseDirectory()
        let manager = FileManager.default
        for name in try manager.contentsOfDirectory(atPath: directory) {
            try manager.removeItem(atPath: (directory as NSString).appendingPathComponent(name))
        }
    }
}
