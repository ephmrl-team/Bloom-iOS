//
//  ChatOrdering.swift
//  Bloom
//

import Foundation

enum ChatOrdering {
    static func sorted(_ chats: [ChatResponse]) -> [ChatResponse] {
        chats.sorted { lhs, rhs in
            if let pinnedFirst = pinnedFirst(lhs, rhs) {
                return pinnedFirst
            }

            let lhsDate = lhs.lastMessage?.date ?? lhs.createdAt
            let rhsDate = rhs.lastMessage?.date ?? rhs.createdAt
            if lhsDate != rhsDate {
                return lhsDate > rhsDate
            }
            return lhs.id > rhs.id
        }
    }

    private static func pinnedFirst(_ lhs: ChatResponse, _ rhs: ChatResponse) -> Bool? {
        if lhs.isPinned != rhs.isPinned {
            return lhs.isPinned
        }
        guard lhs.isPinned else { return nil }

        switch (lhs.pinnedAt, rhs.pinnedAt) {
        case let (left?, right?):
            if left != right {
                return left > right
            }
            return lhs.id > rhs.id
        case (_?, nil):
            return true
        case (nil, _?):
            return false
        case (nil, nil):
            return lhs.id > rhs.id
        }
    }
}
