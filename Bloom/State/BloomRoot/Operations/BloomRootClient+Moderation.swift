//
//  BloomRootClient+Moderation.swift
//  Bloom
//

@preconcurrency import BloomRoot
import Foundation

extension BloomRootClient {
    func blockUser(userID: String) async throws {
        _ = try await run { client in
            try client.blockUser(nil, userID: userID)
        }
    }

    func reportUser(userID: String, reason: String) async throws {
        _ = try await run { client in
            try client.reportUserReason(nil, userID: userID, reason: reason)
        }
    }

    func deleteAccount() async throws {
        _ = try await run { client in
            try client.deleteAccount(nil)
        }
    }
}
