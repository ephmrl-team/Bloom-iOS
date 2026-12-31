//
//  ChatBubbleLayout+Media.swift
//  Bloom
//

import BloomCore
import UIKit

extension ChatBubbleLayout {
    static let mediaMaxWidth: CGFloat = 260
    static let mediaMinHeight: CGFloat = 120
    static let mediaMaxHeight: CGFloat = 320
    static let mediaCaptionSpacing: CGFloat = 12
    static let mediaGridGap: CGFloat = 2
    static let mediaTimeInset: CGFloat = 10
    static let mediaMaxCount = 4

    static func mediaAttachments(in item: MessageItem) -> [MediaAttachment]? {
        let media = item.attachments.filter { $0.kind == "image" || $0.kind == "video" }
        return media.isEmpty ? nil : Array(media.prefix(mediaMaxCount))
    }

    static func mediaMetrics(
        _ item: MessageItem,
        _ attachments: [MediaAttachment],
        _ maxWidth: CGFloat
    ) -> ChatBubbleMetrics {
        let caption = captionMetrics(item, maxWidth: maxWidth)
        let width = min(maxWidth, max(mediaMaxWidth, caption.naturalWidth))
        let tiles = tileFrames(attachments, width: width)
        let mediaHeight = tiles.map(\.maxY).max() ?? mediaMinHeight
        let top = caption.height > 0 ? textInsets.top + caption.height + mediaCaptionSpacing : 0
        let height = top + mediaHeight
        var metrics = ChatBubbleMetrics(
            size: CGSize(width: width, height: height),
            textFrame: captionFrame(height: caption.height, width: width),
            timeFrame: .zero,
            emoji: false
        )
        metrics.attachMedia(ChatMediaMetrics(
            tiles: tiles.map { $0.offsetBy(dx: 0, dy: top) },
            timePillFrame: timePillFrame(date: item.date, width: width, height: height)
        ))
        return metrics
    }

    private static func captionMetrics(
        _ item: MessageItem,
        maxWidth: CGFloat
    ) -> (height: CGFloat, naturalWidth: CGFloat) {
        let caption = item.content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !caption.isEmpty else { return (0, 0) }
        let textWidth = max(1, maxWidth - textInsets.left - textInsets.right)
        let measured = measure(text(for: item, reservesTime: false), width: textWidth)
        let natural = min(maxWidth, max(minWidth, measured.width + textInsets.left + textInsets.right))
        return (measured.height, natural)
    }

    private static func captionFrame(height: CGFloat, width: CGFloat) -> CGRect {
        guard height > 0 else { return .zero }
        return CGRect(
            x: textInsets.left,
            y: textInsets.top,
            width: max(1, width - textInsets.left - textInsets.right),
            height: height
        )
    }

    private static func timePillFrame(date: String, width: CGFloat, height: CGFloat) -> CGRect {
        let time = measure(
            NSAttributedString(string: date, attributes: [.font: timeFont]),
            width: unlimited
        )
        let pill = CGSize(width: time.width + 20, height: time.height + 10)
        return CGRect(
            x: width - pill.width - mediaTimeInset,
            y: height - pill.height - mediaTimeInset,
            width: pill.width,
            height: pill.height
        )
    }

    private static func tileFrames(_ attachments: [MediaAttachment], width: CGFloat) -> [CGRect] {
        if attachments.count == 1 {
            let aspect = aspectRatio(attachments[0])
            let height = min(mediaMaxHeight, max(mediaMinHeight, width * aspect))
            return [CGRect(x: 0, y: 0, width: width, height: height)]
        }
        let tile = max(1, (width - mediaGridGap) / 2)
        return attachments.indices.map { index in
            let column = CGFloat(index % 2)
            let row = CGFloat(index / 2)
            return CGRect(
                x: column * (tile + mediaGridGap),
                y: row * (tile + mediaGridGap),
                width: tile,
                height: tile
            )
        }
    }

    private static func aspectRatio(_ attachment: MediaAttachment) -> CGFloat {
        guard let sourceWidth = attachment.width, let sourceHeight = attachment.height,
              sourceWidth > 0, sourceHeight > 0
        else { return 3.0 / 4.0 }
        return CGFloat(sourceHeight) / CGFloat(sourceWidth)
    }
}
