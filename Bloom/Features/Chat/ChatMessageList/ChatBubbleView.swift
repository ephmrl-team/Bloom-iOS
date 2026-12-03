//
//  ChatBubbleView.swift
//  Bloom
//

import SwiftUI
import UIKit

/// The message bubble drawn with plain views. Every frame arrives precomputed from `ChatBubbleLayout`.
final class ChatBubbleView: UIView {
    private let background = UIView()
    private let textLabel = UILabel()
    private let timeLabel = UILabel()
    private let pill = UIVisualEffectView(effect: UIBlurEffect(style: .systemThinMaterial))
    private var metrics: ChatBubbleMetrics?

    override init(frame: CGRect) {
        super.init(frame: frame)
        background.isUserInteractionEnabled = false
        addSubview(background)

        textLabel.numberOfLines = 0
        textLabel.isUserInteractionEnabled = false
        addSubview(textLabel)

        pill.layer.cornerRadius = ChatBubbleLayout.emojiPillCornerRadius
        pill.layer.cornerCurve = .continuous
        pill.clipsToBounds = true
        pill.isUserInteractionEnabled = false
        addSubview(pill)

        timeLabel.isUserInteractionEnabled = false
        addSubview(timeLabel)
    }

    required init?(coder: NSCoder) {
        nil
    }

    func apply(item: MessageItem, metrics: ChatBubbleMetrics, accent: AppAccent) {
        let textColor = item.me ? UIColor(accent.contentColor) : UIColor(Theme.colors.text)
        self.metrics = metrics
        setNeedsLayout()

        background.isHidden = metrics.emoji
        background.backgroundColor = item.me ? UIColor(accent.color) : .secondarySystemBackground
        background.layer.cornerRadius = ChatBubbleLayout.cornerRadius

        textLabel.textAlignment = .left
        timeLabel.font = ChatBubbleLayout.timeFont
        timeLabel.text = item.date

        if metrics.emoji {
            textLabel.attributedText = nil
            textLabel.font = ChatBubbleLayout.rounded(size: item.emojiSize, weight: .regular)
            textLabel.text = item.content
            pill.isHidden = false
            timeLabel.textColor = UIColor(Theme.colors.text)
        } else {
            textLabel.attributedText = attributedText(item: item, color: textColor)
            pill.isHidden = true
            timeLabel.textColor = textColor.withAlphaComponent(0.5)
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let metrics else { return }
        background.frame = bounds
        textLabel.frame = metrics.textFrame
        if metrics.emoji {
            pill.frame = metrics.timeFrame
            // A radius larger than half the height is not clamped by Core Animation and breaks the shape.
            pill.layer.cornerRadius = metrics.timeFrame.height / 2
            timeLabel.frame = metrics.timeFrame.insetBy(dx: 10, dy: 5)
        } else {
            timeLabel.frame = metrics.timeFrame
        }
    }

    private func attributedText(item: MessageItem, color: UIColor) -> NSAttributedString {
        let text = NSMutableAttributedString(attributedString: ChatBubbleLayout.text(for: item))
        let full = NSRange(location: 0, length: text.length)
        text.addAttribute(.foregroundColor, value: color, range: full)
        // The timestamp is reserved in the text so the bubble never grows, but drawn by the overlay.
        let contentLength = (item.content as NSString).length
        if contentLength < text.length {
            text.addAttribute(
                .foregroundColor,
                value: UIColor.clear,
                range: NSRange(location: contentLength, length: text.length - contentLength)
            )
        }
        return text
    }
}
