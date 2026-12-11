//
//  MockChatState.swift
//  Bloom
//

#if DEBUG
    import Foundation

    struct MockChatState {
        var mutedChatIDs: Set<Int> = []
        var pinnedChatIDs: Set<Int> = []
        var pinnedAtByChatID: [Int: Date] = [:]

        func encodedChats() -> Data? {
            try? MockData.encodedChats(
                mutedChatIDs: mutedChatIDs,
                pinnedChatIDs: pinnedChatIDs,
                pinnedAt: pinnedAtByChatID
            )
        }
    }
#endif
