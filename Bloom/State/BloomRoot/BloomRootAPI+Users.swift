import Foundation

extension BloomRootAPI {
    func user(id: String) async throws -> User {
        try await client.getOrFetchUser(id: id)
    }

    func freshUser(id: String) async throws -> User {
        try await client.getUser(id: id)
    }
}
