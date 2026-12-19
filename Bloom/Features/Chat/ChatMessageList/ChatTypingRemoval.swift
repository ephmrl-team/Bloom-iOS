//
//  ChatTypingRemoval.swift
//  Bloom
//

import BloomCore

/// A typing row waiting to be removed, either before or during its fade-out.
enum ChatTypingRemoval {
    struct Pending {
        let rows: ChatMessageCollectionController.Rows
        let index: Int
        let removedID: MessageRow.RowID?
        let change: ChatFeedUpdate.RowChange
    }

    case idle
    case removing(Pending)
    case fading(Pending)

    var pending: Pending? {
        switch self {
        case .idle:
            return nil
        case let .removing(pending), let .fading(pending):
            return pending
        }
    }

    var isRemoving: Bool {
        pending != nil
    }

    mutating func cancel() {
        self = .idle
    }
}
