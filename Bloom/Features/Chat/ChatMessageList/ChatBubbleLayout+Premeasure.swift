//
//  ChatBubbleLayout+Premeasure.swift
//  Bloom
//

import BloomCore
import UIKit

extension ChatBubbleLayout {
    private final class MetricsBox: @unchecked Sendable {
        let item: MessageItem
        let metrics: ChatBubbleMetrics

        init(item: MessageItem, metrics: ChatBubbleMetrics) {
            self.item = item
            self.metrics = metrics
        }
    }

    private nonisolated(unsafe) static let premeasured: NSCache<NSString, MetricsBox> = {
        let cache = NSCache<NSString, MetricsBox>()
        cache.countLimit = 500
        return cache
    }()

    /// Measures a page off the main thread; `metrics` reuses the result when the rows land.
    static func premeasure(
        _ requests: [(item: MessageItem, replyCount: Int)],
        width: CGFloat,
        showsReplyChrome: Bool
    ) {
        for request in requests {
            let key = cacheKey(
                item: request.item,
                width: width,
                replyCount: request.replyCount,
                showsReplyChrome: showsReplyChrome
            )
            let metrics = metrics(
                for: request.item,
                width: width,
                replyCount: request.replyCount,
                showsReplyChrome: showsReplyChrome
            )
            premeasured.setObject(
                MetricsBox(item: request.item, metrics: metrics),
                forKey: key
            )
        }
    }

    static func cachedMetrics(
        for item: MessageItem,
        width: CGFloat,
        replyCount: Int,
        chrome showsReplyChrome: Bool
    ) -> ChatBubbleMetrics? {
        let key = cacheKey(
            item: item,
            width: width,
            replyCount: replyCount,
            showsReplyChrome: showsReplyChrome
        )
        guard let box = premeasured.object(forKey: key), box.item == item else { return nil }
        return box.metrics
    }

    private static func cacheKey(
        item: MessageItem,
        width: CGFloat,
        replyCount: Int,
        showsReplyChrome: Bool
    ) -> NSString {
        "\(item.renderID.uuidString)|\(width)|\(replyCount)|\(showsReplyChrome)" as NSString
    }
}
