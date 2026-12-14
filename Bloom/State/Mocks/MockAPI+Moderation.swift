//
//  MockAPI+Moderation.swift
//  Bloom
//

#if DEBUG
    import Foundation

    @MainActor
    extension MockAPI {
        func blockUser(id _: String) async throws {
            try await Task.sleep(for: .milliseconds(150))
        }

        func reportUser(id _: String, reason _: String) async throws {
            try await Task.sleep(for: .milliseconds(150))
        }

        func deleteAccount() async throws {
            try await Task.sleep(for: .milliseconds(150))
        }
    }
#endif
