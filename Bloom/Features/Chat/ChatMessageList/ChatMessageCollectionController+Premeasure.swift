//
//  ChatMessageCollectionController+Premeasure.swift
//  Bloom
//

import BloomCore
import UIKit

extension ChatMessageCollectionController {
    /// Warms bubble metrics for an older page on a background task before the store publishes it.
    func premeasureOlderPage(_ items: [MessageItem]) async {
        let width = collectionView.bounds.width
        guard width > 0, !items.isEmpty else { return }
        let requests = premeasureRequests(for: items)
        let showsReplyChrome = feed.showsReplyChrome
        await Task.detached(priority: .utility) {
            ChatBubbleLayout.premeasure(requests, width: width, showsReplyChrome: showsReplyChrome)
        }.value
    }

    private func premeasureRequests(
        for items: [MessageItem]
    ) -> [(item: MessageItem, replyCount: Int)] {
        var counts: [Int: Int] = [:]
        for case let .message(item, _, _) in rows where item.replyToID != nil {
            counts[item.threadID, default: 0] += 1
        }
        for item in items where item.replyToID != nil {
            counts[item.threadID, default: 0] += 1
        }
        return items.map { item in
            let loaded = counts[item.id] ?? 0
            let replyCount = item.threadRootID == nil ? max(loaded, item.threadReplyCount ?? 0) : loaded
            return (item, replyCount)
        }
    }
}
