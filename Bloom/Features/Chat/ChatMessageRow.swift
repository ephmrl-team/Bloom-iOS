//
//  ChatMessageRow.swift
//  Bloom
//

import SwiftUI

struct ChatMessageRow: View {
    let item: MessageItem
    let seenID: Int
    let isGroupStart: Bool
    let isGroupEnd: Bool

    @Environment(MessagesStore.self) private var store

    var body: some View {
        ChatMessageAppearance(
            item: item,
            isSeen: item.id > 0 && item.id <= seenID,
            animate: store.appearingMessageIDs.contains(item.renderID),
            isGroupStart: isGroupStart,
            isGroupEnd: isGroupEnd
        ) {
            store.didShowMessage(item.renderID)
        }
    }
}
