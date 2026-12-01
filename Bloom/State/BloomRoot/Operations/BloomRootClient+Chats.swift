@preconcurrency import BloomKit
import Foundation

extension BloomRootClient {
    func createChat(_ request: CreateChatRequest) async throws -> ChatResponse {
        let data = try await run { client in
            let sdkRequest = ClientCreateChatRequest()
            sdkRequest.userID = request.userId
            sdkRequest.mlKem768PublicKey = request.mlKem768PublicKey
            sdkRequest.x448PublicKey = request.x448PublicKey
            sdkRequest.ed448PublicKey = request.ed448PublicKey
            return try client.createChat(sdkRequest)
        }
        return try BloomRootJSON.makeDecoder().decode(ChatResponse.self, from: data)
    }

    func getChats() async throws -> [ChatResponse] {
        let data = try await run { client in
            try client.getChats()
        }
        return try BloomRootJSON.makeDecoder().decode([ChatResponse].self, from: data)
    }

    func getLocalChats() async throws -> [ChatResponse] {
        let data = try await run { client in
            try client.getLocalChats()
        }
        return try BloomRootJSON.makeDecoder().decode([ChatResponse].self, from: data)
    }

    func startChatsSync() {
        client.startChatsSync()
    }

    func stopChatsSync() {
        client.stopChatsSync()
    }

    func registerChatsListener(_ listener: ClientChatsListenerProtocol?) {
        client.register(listener)
    }

    func unregisterChatsListener() {
        client.unregisterChatsListener()
    }
}
