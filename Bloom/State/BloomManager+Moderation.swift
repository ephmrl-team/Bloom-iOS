//
//  BloomManager+Moderation.swift
//  Bloom
//

import OSLog

extension BloomManager {
    func blockUser(id: String) async {
        do {
            try await backend.blockUser(id: id)
        } catch {
            Logger.bloom.error("block user failed: \(error, privacy: .public)")
        }
    }

    func reportUser(id: String, reason: String) async {
        do {
            try await backend.reportUser(id: id, reason: reason)
        } catch {
            Logger.bloom.error("report user failed: \(error, privacy: .public)")
        }
    }

    @discardableResult
    func deleteAccount() async -> Bool {
        do {
            try await backend.deleteAccount()
        } catch {
            Logger.bloom.error("delete account failed: \(error, privacy: .public)")
            return false
        }
        await logout()
        return true
    }
}
