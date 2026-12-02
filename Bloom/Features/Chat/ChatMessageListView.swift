//
//  ChatMessageListView.swift
//  Bloom
//

import SwiftUI

/// The lazy message list: the older-page spinner, day headers, bubbles and the bottom sentinel.
struct ChatMessageListView: View {
    let seenID: Int

    @Environment(MessagesStore.self) private var store

    var body: some View {
        LazyVStack(spacing: 0) {
            olderLoader

            ForEach(store.rows) { row in
                rowView(row)
            }

            ChatMessageKeyboardHold()
        }
        .scrollTargetLayout()
    }

    @ViewBuilder
    private var olderLoader: some View {
        if store.hasMore, !store.data.isEmpty {
            ProgressView()
                .frame(maxWidth: .infinity)
                .padding(.vertical, Theme.spacing.md)
        }
    }

    @ViewBuilder
    private func rowView(_ row: MessageRow) -> some View {
        switch row {
        case let .day(_, title):
            Text(title)
                .font(.system(.footnote, design: .rounded, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, Theme.spacing.sm)
        case let .message(item, isGroupStart, isGroupEnd):
            ChatMessageRow(
                item: item,
                seenID: seenID,
                isGroupStart: isGroupStart,
                isGroupEnd: isGroupEnd
            )
        }
    }
}
