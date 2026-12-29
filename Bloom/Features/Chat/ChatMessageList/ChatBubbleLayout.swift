//
//  ChatBubbleLayout.swift
//  Bloom
//

import BloomCore
import UIKit

/// Sizes and inner frames of one bubble, computed once per message and width.
struct ChatBubbleMetrics: Equatable {
    let size: CGSize
    let textFrame: CGRect
    let timeFrame: CGRect
    let emoji: Bool
    /// The quote above the bubble; nil when the message answers nothing.
    private(set) var quoteSize: CGSize?
    /// The "N replies" badge below the bubble; nil when nobody answered it.
    private(set) var threadSize: CGSize?
    private(set) var threadText: String?
    /// The link preview card below the text; nil when the message has no preview.
    private(set) var preview: ChatLinkPreviewMetrics?
    /// The voice message controls; nil for every non-voice bubble.
    private(set) var voice: ChatVoiceMetrics?

    init(size: CGSize, textFrame: CGRect, timeFrame: CGRect, emoji: Bool) {
        self.size = size
        self.textFrame = textFrame
        self.timeFrame = timeFrame
        self.emoji = emoji
        quoteSize = nil
        threadSize = nil
        threadText = nil
        preview = nil
        voice = nil
    }

    mutating func attachPreview(_ preview: ChatLinkPreviewMetrics) {
        self.preview = preview
    }

    mutating func attachVoice(_ voice: ChatVoiceMetrics) {
        self.voice = voice
    }

    mutating func attachQuote(_ size: CGSize) {
        quoteSize = size
    }

    mutating func attachThread(_ size: CGSize, text: String) {
        threadSize = size
        threadText = text
    }

    /// The bubble plus its quote and badge, without the row's top spacing.
    var contentHeight: CGFloat {
        size.height
            + (quoteSize.map { $0.height + ChatBubbleLayout.quoteGap } ?? 0)
            + (threadSize.map { $0.height + ChatBubbleLayout.threadGap } ?? 0)
    }
}

/// Deterministic bubble layout: no Auto Layout, no estimated sizes, no measurement while scrolling.
nonisolated enum ChatBubbleLayout {
    static let horizontalMargin: CGFloat = Theme.spacing.lg
    static let sideSpacer: CGFloat = 55
    static let minWidth: CGFloat = 60
    static let minHeight: CGFloat = 40
    static let cornerRadius: CGFloat = 24
    static let emojiPillCornerRadius: CGFloat = 20
    static let statusPillSize: CGFloat = 21
    /// The pill hangs off the bubble corner by this much.
    static let statusPillOffset: CGFloat = 4

    static let typingSize = CGSize(width: 64, height: 43)
    /// The typing morph and the row-height animation have to share one timing.
    static let typingMorphDuration: TimeInterval = 0.3
    /// The reveal a new message and the typing bubble share: a 135 pt rise from the composer.
    static let appearanceRise: CGFloat = 135
    static let appearanceDuration: TimeInterval = 0.375

    nonisolated(unsafe) static let bodyFont = rounded(size: 17, weight: .regular)
    nonisolated(unsafe) static let timeFont = rounded(size: 12, weight: .regular)
    nonisolated(unsafe) static let dayFont = rounded(size: 13, weight: .medium)
    nonisolated(unsafe) static let statusFont = rounded(size: 11, weight: .semibold)

    nonisolated(unsafe) static let quoteFont = rounded(size: 14, weight: .regular)
    nonisolated(unsafe) static let threadFont = rounded(size: 14, weight: .regular)
    static let quoteGap: CGFloat = Theme.spacing.xxs
    static let threadGap: CGFloat = Theme.spacing.xs
    static let capsuleHeight: CGFloat = 26
    /// Left inset, icon, gap and right inset of the quote capsule.
    static let quoteChrome: CGFloat = 46
    /// A quote never grows past this, so a long message cannot push the bubble out of the row.
    static let quoteTextLimit: CGFloat = 150
    /// Left inset, icon, two 5 pt gaps and right inset of the reply count.
    static let threadChrome: CGFloat = 60

    static let textInsets = UIEdgeInsets(top: 11, left: 15, bottom: 11, right: 15)
    /// Own bubbles leave room for the status pill; incoming bubbles keep the tight inset.
    static let ownTimeInset = CGSize(width: 18, height: 10)
    static let incomingTimeInset = CGSize(width: 13, height: 9)
    /// Space kept between the last line of an own message and its timestamp.
    private static let ownTimeGap: CGFloat = 12
    static let unlimited: CGFloat = 100_000
    private static let ownGapKern: CGFloat = {
        let space = measure(NSAttributedString(string: " ", attributes: [.font: timeFont]), width: unlimited)
        return ownTimeGap - space.width
    }()

    static func rounded(size: CGFloat, weight: UIFont.Weight) -> UIFont {
        let font = UIFont.systemFont(ofSize: size, weight: weight)
        guard let descriptor = font.fontDescriptor.withDesign(.rounded) else { return font }
        return UIFont(descriptor: descriptor, size: size)
    }

    static func metrics(
        for item: MessageItem,
        width: CGFloat,
        replyCount: Int = 0,
        showsReplyChrome: Bool = true
    ) -> ChatBubbleMetrics {
        if let cached = cachedMetrics(for: item, width: width, replyCount: replyCount, chrome: showsReplyChrome) {
            return cached
        }
        if item.isTyping {
            return ChatBubbleMetrics(size: typingSize, textFrame: .zero, timeFrame: .zero, emoji: false)
        }
        let maxWidth = max(1, width - horizontalMargin * 2 - sideSpacer)
        var metrics: ChatBubbleMetrics
        if voiceAttachment(in: item) != nil {
            metrics = voiceMetrics(item, maxWidth)
        } else if item.isOnlyEmojis {
            metrics = emojiMetrics(item, maxWidth)
        } else if let preview = item.preview, hasPreviewContent(preview) {
            metrics = previewMetrics(item, preview, maxWidth)
        } else {
            metrics = textMetrics(item, maxWidth)
        }
        if showsReplyChrome {
            attachReplyChrome(to: &metrics, item: item, replyCount: replyCount, maxWidth: maxWidth)
        }
        return metrics
    }

    private static func attachReplyChrome(
        to metrics: inout ChatBubbleMetrics,
        item: MessageItem,
        replyCount: Int,
        maxWidth: CGFloat
    ) {
        if let preview = item.replyPreview {
            let limit = min(maxWidth, quoteTextLimit + quoteChrome)
            metrics.attachQuote(capsuleSize(text: preview, font: quoteFont, chrome: quoteChrome, maxWidth: limit))
        }
        if replyCount > 0 {
            let text = String(localized: "\(replyCount) replies")
            let size = capsuleSize(text: text, font: threadFont, chrome: threadChrome, maxWidth: maxWidth)
            metrics.attachThread(size, text: text)
        }
    }

    private static func capsuleSize(
        text: String,
        font: UIFont,
        chrome: CGFloat,
        maxWidth: CGFloat
    ) -> CGSize {
        let measured = measure(NSAttributedString(string: text, attributes: [.font: font]), width: unlimited)
        let width = min(maxWidth, max(minWidth, measured.width + chrome))
        return CGSize(width: width, height: capsuleHeight)
    }

    /// The content with the timestamp reserved at the end, exactly like the SwiftUI bubble.
    static func text(for item: MessageItem, reservesTime: Bool = true) -> NSAttributedString {
        let text = NSMutableAttributedString(
            string: item.content,
            attributes: [.font: bodyFont]
        )
        guard reservesTime else { return text }
        let timestamp: [NSAttributedString.Key: Any] = [.font: timeFont, .foregroundColor: UIColor.clear]
        let gap = NSMutableAttributedString(string: " ", attributes: timestamp)
        if item.me {
            gap.addAttribute(.kern, value: ownGapKern, range: NSRange(location: 0, length: 1))
        } else {
            gap.append(NSAttributedString(string: "\u{00A0}", attributes: timestamp))
        }
        text.append(gap)
        text.append(NSAttributedString(string: item.date, attributes: timestamp))
        return text
    }

    private static func textMetrics(_ item: MessageItem, _ maxWidth: CGFloat) -> ChatBubbleMetrics {
        let maxTextWidth = max(1, maxWidth - textInsets.left - textInsets.right)
        let measured = measure(text(for: item), width: maxTextWidth)
        let width = min(maxWidth, max(minWidth, measured.width + textInsets.left + textInsets.right))
        let height = max(minHeight, measured.height + textInsets.top + textInsets.bottom)
        let time = measure(NSAttributedString(string: item.date, attributes: [.font: timeFont]), width: unlimited)
        let timeInset = item.me ? ownTimeInset : incomingTimeInset
        return ChatBubbleMetrics(
            size: CGSize(width: width, height: height),
            textFrame: CGRect(
                x: textInsets.left,
                y: textInsets.top,
                width: width - textInsets.left - textInsets.right,
                height: height - textInsets.top - textInsets.bottom
            ),
            timeFrame: CGRect(
                x: width - timeInset.width - time.width,
                y: height - timeInset.height - time.height,
                width: time.width,
                height: time.height
            ),
            emoji: false
        )
    }

    private static func emojiMetrics(_ item: MessageItem, _ maxWidth: CGFloat) -> ChatBubbleMetrics {
        let font = rounded(size: item.emojiSize, weight: .regular)
        let measured = measure(NSAttributedString(string: item.content, attributes: [.font: font]), width: maxWidth)
        let width = min(maxWidth, max(1, measured.width))
        let padding = item.isSingleEmoji ? 0 : Theme.spacing.xxl
        let height = measured.height + padding
        let time = measure(NSAttributedString(string: item.date, attributes: [.font: timeFont]), width: unlimited)
        let pill = CGSize(width: time.width + 20, height: time.height + 10)
        return ChatBubbleMetrics(
            size: CGSize(width: width, height: height),
            textFrame: CGRect(x: 0, y: 0, width: width, height: measured.height),
            timeFrame: CGRect(
                x: item.me ? width - pill.width : 0,
                y: height - pill.height,
                width: pill.width,
                height: pill.height
            ),
            emoji: true
        )
    }

    static func measure(_ string: NSAttributedString, width: CGFloat) -> CGSize {
        let rect = string.boundingRect(
            with: CGSize(width: width, height: unlimited),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            context: nil
        )
        return CGSize(width: ceil(rect.width), height: ceil(rect.height))
    }
}
