//
//  ChatMenuActions.swift
//  Bloom
//

import Foundation

/// What the menu can do with the lifted message. The row owns the callbacks.
struct ChatMenuActions {
    var copy: () -> Void = {}
    var reply: (() -> Void)?
    var forward: (() -> Void)?
    var resend: (() -> Void)?
    var delete: (() -> Void)?
    var deleteForEveryone: (() -> Void)?
    var deleteForMe: (() -> Void)?

    var rows: [ChatMenuAction] {
        var rows: [ChatMenuAction] = [.copy]
        if reply != nil {
            rows.append(.reply)
        }
        if resend != nil {
            rows.append(.resend)
        }
        if forward != nil {
            rows.append(.forward)
        }
        if delete != nil || deleteForEveryone != nil || deleteForMe != nil {
            rows.append(.delete)
        }
        return rows
    }

    var deleteRows: [ChatMenuAction] {
        var rows: [ChatMenuAction] = []
        if deleteForEveryone != nil {
            rows.append(.deleteForEveryone)
        }
        if deleteForMe != nil {
            rows.append(.deleteForMe)
        }
        return rows
    }
}

enum ChatMenuAction {
    case copy
    case reply
    case forward
    case resend
    case delete
    case deleteForEveryone
    case deleteForMe
}
