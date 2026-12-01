@preconcurrency import BloomRoot
import Foundation

extension BloomRootClient {
    func createChat(_ request: CreateChatRequest) async throws -> ChatResponse {
        let data = try await run { client in
            let sdkRequest = ClientCreateChatRequest()
            sdkRequest.userID = request.userId
            return try client.createChat(nil, receiverUser: sdkRequest)
        }
        return try BloomRootJSON.makeDecoder().decode(ChatResponse.self, from: data)
    }

    func getChatsData() async throws -> Data {
        try await run { client in
            try client.getChats(nil)
        }
    }

    func getChats() async throws -> [ChatResponse] {
        let data = try await getChatsData()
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
