//
//  ChatMessageCollectionController+ApplyState.swift
//  Bloom
//

import BloomCore
import Foundation

extension ChatMessageCollectionController {
    struct ApplyState {
        let rows: [MessageRow]
        let appearing: Set<UUID>
        let seenID: Int
        let force: Bool
        let rowChange: ChatFeedUpdate.RowChange
    }
}
