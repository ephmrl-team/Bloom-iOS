//
//  ChatBubbleLayout.swift
//  Bloom
//

import UIKit

/// Sizes and inner frames of one bubble, computed once per message and width.
struct ChatBubbleMetrics {
    let size: CGSize
    let textFrame: CGRect
    let timeFrame: CGRect
    let emoji: Bool
}

/// Deterministic bubble layout: no Auto Layout, no estimated sizes, no measurement while scrolling.
enum ChatBubbleLayout {
    static let horizontalMargin: CGFloat = Theme.spacing.lg
    static let sideSpacer: CGFloat = 55
    static let minWidth: CGFloat = 60
    static let minHeight: CGFloat = 40
    static let cornerRadius: CGFloat = 22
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

    static let bodyFont = rounded(size: 17, weight: .regular)
    static let timeFont = rounded(size: 13, weight: .regular)
    static let dayFont = rounded(size: 13, weight: .medium)
    static let statusFont = rounded(size: 11, weight: .semibold)

    private static let textInsets = UIEdgeInsets(top: 11, left: 15, bottom: 11, right: 15)
    /// Own bubbles leave room for the status pill; incoming bubbles keep the tight inset.
    private static let ownTimeInset = CGSize(width: 18, height: 10)
    private static let incomingTimeInset = CGSize(width: 13, height: 9)
    /// Space kept between the last line of an own message and its timestamp.
    private static let ownTimeGap: CGFloat = 12
    private static let unlimited: CGFloat = 100_000

    static func rounded(size: CGFloat, weight: UIFont.Weight) -> UIFont {
        let font = UIFont.systemFont(ofSize: size, weight: weight)
        guard let descriptor = font.fontDescriptor.withDesign(.rounded) else { return font }
        return UIFont(descriptor: descriptor, size: size)
    }

    static func metrics(for item: MessageItem, width: CGFloat) -> ChatBubbleMetrics {
        if item.isTyping {
            return ChatBubbleMetrics(size: typingSize, textFrame: .zero, timeFrame: .zero, emoji: false)
        }
        let maxWidth = max(1, width - horizontalMargin * 2 - sideSpacer)
        return item.isOnlyEmojis ? emojiMetrics(item, maxWidth) : textMetrics(item, maxWidth)
    }

    /// The content with the timestamp reserved at the end, exactly like the SwiftUI bubble.
    static func text(for item: MessageItem) -> NSAttributedString {
        let text = NSMutableAttributedString(
            string: item.content,
            attributes: [.font: bodyFont]
        )
        let timestamp: [NSAttributedString.Key: Any] = [.font: timeFont, .foregroundColor: UIColor.clear]
        let gap = NSMutableAttributedString(string: " ", attributes: timestamp)
        if item.me {
            let space = measure(NSAttributedString(string: " ", attributes: [.font: timeFont]), width: unlimited)
            gap.addAttribute(.kern, value: ownTimeGap - space.width, range: NSRange(location: 0, length: 1))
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

    private static func measure(_ string: NSAttributedString, width: CGFloat) -> CGSize {
        let rect = string.boundingRect(
            with: CGSize(width: width, height: unlimited),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            context: nil
        )
        return CGSize(width: ceil(rect.width), height: ceil(rect.height))
    }
}
