//
//  ChatVoiceView.swift
//  Bloom
//

import BloomCore
import SwiftUI
import UIKit

/// Play/pause, waveform and duration of a voice message bubble.
final class ChatVoiceView: UIView {
    private let playButton = UIButton(type: .system)
    private let iconView = ChatBlurReplaceIconView(iconName: "play", iconSize: 24)
    private let loadingRing = ChatVoiceLoadingRingView()
    private let waveformView = ChatVoiceWaveformView()
    private let durationLabel = UILabel()
    private var metrics: ChatVoiceMetrics?
    var onPlay: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        playButton.addTarget(self, action: #selector(handlePlay), for: .touchUpInside)
        playButton.clipsToBounds = true
        addSubview(playButton)
        playButton.addSubview(iconView)
        playButton.addSubview(loadingRing)
        addSubview(waveformView)
        durationLabel.font = ChatBubbleLayout.timeFont
        durationLabel.textAlignment = .left
        addSubview(durationLabel)
    }

    required init?(coder: NSCoder) {
        nil
    }

    func configure(
        item: MessageItem,
        attachment: MediaAttachment,
        metrics: ChatVoiceMetrics,
        accent: AppAccent
    ) {
        self.metrics = metrics
        let duration = Double(attachment.durationMs ?? 0) / 1000
        durationLabel.text = Self.format(duration)
        let content = item.me ? accent.uiContentColor : UIColor(Theme.colors.text)
        durationLabel.textColor = content.withAlphaComponent(0.5)
        if item.me {
            playButton.backgroundColor = UIColor(
                Theme.colors.shiftedPreviewBackground(from: accent.color, accent: accent)
            )
        } else {
            playButton.backgroundColor = accent.uiColor
        }
        iconView.tintColor = accent.uiContentColor
        loadingRing.setTint(accent.uiContentColor)
        waveformView.configure(waveform: attachment.waveform, isOutgoing: item.me, accent: accent)
        iconView.setIcon("play", animated: false)
        setState(progress: 0, isPlaying: false, isLoading: false)
        setNeedsLayout()
    }

    func setState(progress: Double, isPlaying: Bool, isLoading: Bool) {
        waveformView.progress = progress
        loadingRing.setAnimating(isLoading)
        iconView.isHidden = isLoading
        if isLoading {
            playButton.accessibilityLabel = String(localized: "Loading voice message")
        } else {
            iconView.setIcon(isPlaying ? "pause" : "play", animated: true)
            playButton.accessibilityLabel = isPlaying
                ? String(localized: "Pause voice message")
                : String(localized: "Play voice message")
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let metrics else { return }
        playButton.frame = metrics.playFrame
        playButton.layer.cornerRadius = metrics.playFrame.width / 2
        let ringSize: CGFloat = 22
        loadingRing.frame = CGRect(
            x: (metrics.playFrame.width - ringSize) / 2,
            y: (metrics.playFrame.height - ringSize) / 2,
            width: ringSize,
            height: ringSize
        )
        iconView.frame = CGRect(
            x: (metrics.playFrame.width - 24) / 2,
            y: (metrics.playFrame.height - 24) / 2,
            width: 24,
            height: 24
        )
        waveformView.frame = metrics.waveformFrame
        durationLabel.frame = metrics.durationFrame
    }

    @objc private func handlePlay() {
        onPlay?()
    }

    private static func format(_ seconds: TimeInterval) -> String {
        let value = max(0, Int(seconds.rounded()))
        return String(format: "%d:%02d", value / 60, value % 60)
    }
}
