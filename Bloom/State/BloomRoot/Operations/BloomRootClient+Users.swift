@preconcurrency import BloomKit
import Foundation

extension BloomRootClient {
    func getMe() async throws -> User {
        let data = try await run { client in
            try client.getMe()
        }
        return try BloomRootJSON.makeDecoder().decode(User.self, from: data)
    }

    func getOrFetchMe() async throws -> User {
        let data = try await run { client in
            try client.getOrFetchMe()
        }
        return try BloomRootJSON.makeDecoder().decode(User.self, from: data)
    }

    func getUser(id: String) async throws -> User {
        let data = try await run { client in
            try client.getUser(id)
        }
        return try BloomRootJSON.makeDecoder().decode(User.self, from: data)
    }

    func editUser(_ request: EditRequest) async throws -> EditUserResponse {
        let data = try await run { client in
            let sdkRequest = ClientEditRequest()
            sdkRequest.username = request.username
            sdkRequest.hasUsername = request.hasUsername
            sdkRequest.displayName = request.displayName
            sdkRequest.hasDisplayName = request.hasDisplayName
            sdkRequest.description = request.description
            sdkRequest.hasDescription = request.hasDescription
            return try client.editUser(sdkRequest)
        }
        return try BloomRootJSON.makeDecoder().decode(EditUserResponse.self, from: data)
    }

    func searchUsers(query: String) async throws -> [User] {
        let data = try await run { client in
            try client.searchUsers(query)
        }
        return try BloomRootJSON.makeDecoder().decode([User].self, from: data)
    }

    func registerUserListener(_ listener: ClientUserListenerProtocol?) {
        client.register(listener)
    }

    func unregisterUserListener() {
        client.unregisterUserListener()
    }
}
