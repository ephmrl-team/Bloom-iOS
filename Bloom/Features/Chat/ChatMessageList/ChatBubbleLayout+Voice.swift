//
//  ChatBubbleLayout+Voice.swift
//  Bloom
//

import BloomCore
import UIKit

extension ChatBubbleLayout {
    static let voiceBubbleWidth: CGFloat = 228
    static let voiceBubbleHeight: CGFloat = 58

    static func voiceAttachment(in item: MessageItem) -> MediaAttachment? {
        item.attachments.first { $0.kind == "voice" }
    }

    static func voiceMetrics(_ item: MessageItem, _ maxWidth: CGFloat) -> ChatBubbleMetrics {
        let width = min(maxWidth, voiceBubbleWidth)
        let height = voiceBubbleHeight
        let time = measure(
            NSAttributedString(string: item.date, attributes: [.font: timeFont]),
            width: unlimited
        )
        let timeInset = item.me ? ownTimeInset : incomingTimeInset
        let timeFrame = CGRect(
            x: width - timeInset.width - time.width,
            y: height - timeInset.height - time.height,
            width: time.width,
            height: time.height
        )
        var metrics = ChatBubbleMetrics(
            size: CGSize(width: width, height: height),
            textFrame: .zero,
            timeFrame: timeFrame,
            emoji: false
        )
        metrics.attachVoice(voiceFrames(width: width))
        return metrics
    }

    private static func voiceFrames(width: CGFloat) -> ChatVoiceMetrics {
        let playFrame = CGRect(x: 10, y: 10, width: 36, height: 36)
        let durationFrame = CGRect(x: width - 10 - 48, y: 12, width: 48, height: 20)
        let waveformFrame = CGRect(
            x: playFrame.maxX + 8,
            y: 15,
            width: max(1, durationFrame.minX - playFrame.maxX - 16),
            height: 24
        )
        return ChatVoiceMetrics(
            playFrame: playFrame,
            waveformFrame: waveformFrame,
            durationFrame: durationFrame
        )
    }
}
