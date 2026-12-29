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
    private let spinner = UIActivityIndicatorView(style: .medium)
    private let waveformView = ChatVoiceWaveformView()
    private let durationLabel = UILabel()
    private var metrics: ChatVoiceMetrics?
    var onPlay: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        playButton.addTarget(self, action: #selector(handlePlay), for: .touchUpInside)
        playButton.layer.cornerRadius = Theme.composer.actionSize / 2
        playButton.clipsToBounds = true
        addSubview(playButton)
        spinner.hidesWhenStopped = true
        addSubview(spinner)
        addSubview(waveformView)
        durationLabel.font = UIFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        durationLabel.textAlignment = .right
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
        let content = item.me ? UIColor(accent.contentColor) : UIColor(Theme.colors.text)
        durationLabel.textColor = content.withAlphaComponent(0.65)
        playButton.backgroundColor = UIColor(Theme.colors.foregroundTransparent)
        playButton.tintColor = content
        spinner.color = content
        waveformView.configure(waveform: attachment.waveform, isOutgoing: item.me, accent: accent)
        setState(progress: 0, isPlaying: false, isLoading: false)
        setNeedsLayout()
    }

    func setState(progress: Double, isPlaying: Bool, isLoading: Bool) {
        waveformView.progress = progress
        spinner.isHidden = !isLoading
        playButton.isHidden = isLoading
        if isLoading {
            spinner.startAnimating()
        } else {
            spinner.stopAnimating()
            let symbol = isPlaying ? "pause.fill" : "play.fill"
            playButton.setImage(UIImage(systemName: symbol), for: .normal)
            playButton.accessibilityLabel = isPlaying
                ? String(localized: "Pause voice message")
                : String(localized: "Play voice message")
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let metrics else { return }
        playButton.frame = metrics.playFrame
        spinner.frame = CGRect(x: metrics.playFrame.midX - 10, y: metrics.playFrame.midY - 10, width: 20, height: 20)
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
