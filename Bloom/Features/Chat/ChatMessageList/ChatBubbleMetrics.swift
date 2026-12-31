//
//  ChatBubbleMetrics.swift
//  Bloom
//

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
    /// The photo/video tiles; nil for bubbles without media.
    private(set) var media: ChatMediaMetrics?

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
        media = nil
    }

    mutating func attachPreview(_ preview: ChatLinkPreviewMetrics) {
        self.preview = preview
    }

    mutating func attachVoice(_ voice: ChatVoiceMetrics) {
        self.voice = voice
    }

    mutating func attachMedia(_ media: ChatMediaMetrics) {
        self.media = media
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
