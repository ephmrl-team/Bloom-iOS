//
//  ChatVoiceMiniPlayerView.swift
//  Bloom
//

import BloomCore
import SwiftUI
import UIKit

/// Inset glass player under the toolbar: play/pause, waveform, speed and close controls.
final class ChatVoiceMiniPlayerView: UIView {
    static let height = Theme.composer.controlSize

    private let capsuleView = UIView()
    private let glassView = UIVisualEffectView(effect: ChatGlassEffect.regular)
    private let playButton = UIButton(type: .system)
    private let iconView = ChatBlurReplaceIconView(iconName: "play", iconSize: 24)
    private let loadingRing = ChatVoiceLoadingRingView()
    private let waveformView = ChatVoiceWaveformView()
    private let speedButton = UIButton(type: .system)
    private let closeButton = UIButton(type: .system)
    private let closeView = ChatBlurReplaceIconView(iconName: "x.mark", iconSize: 18)
    private var configuredKey = ""
    private var configuredGlass = ""
    private var displayedSpeed = ""
    private var isShown = false

    var onPlayPause: (() -> Void)?
    var onSpeed: (() -> Void)?
    var onClose: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        clipsToBounds = false
        ChatBlurIconRenderer.preload(["play", "pause", "x.mark"])
        configureViews()
        configureControls()
    }

    required init?(coder: NSCoder) {
        nil
    }

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        capsuleView.frame.contains(point)
    }

    func configure(attachment: MediaAttachment, accent: AppAccent, clearGlass: Bool) {
        let glass = clearGlass ? "clear" : "regular"
        if glass != configuredGlass {
            configuredGlass = glass
            glassView.effect = ChatGlassEffect.effect(clearGlass: clearGlass)
        }
        let key = "\(attachment.id)|\(accent.rawValue)"
        guard key != configuredKey else { return }
        configuredKey = key
        waveformView.configure(waveform: attachment.waveform, isOutgoing: false, accent: accent)
    }

    func setState(progress: Double, isPlaying: Bool, isLoading: Bool, rate: Float) {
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
        let speed = Self.speedText(rate)
        guard speed != displayedSpeed else { return }
        displayedSpeed = speed
        speedButton.setTitle(speed, for: .normal)
        speedButton.accessibilityValue = speed
    }

    func setVisible(_ visible: Bool, animated: Bool) {
        guard visible != isShown else { return }
        isShown = visible
        if visible {
            show(animated: animated)
        } else {
            hide(animated: animated)
        }
    }
}

extension ChatVoiceMiniPlayerView {
    override func layoutSubviews() {
        super.layoutSubviews()
        let metrics = ChatVoiceMiniPlayerMetrics(bounds: bounds)
        capsuleView.frame = metrics.capsuleFrame
        glassView.frame = capsuleView.bounds
        capsuleView.layer.cornerRadius = Self.height / 2
        glassView.layer.cornerRadius = Self.height / 2
        playButton.frame = metrics.playFrame
        iconView.frame = metrics.iconFrame
        loadingRing.frame = metrics.ringFrame
        waveformView.frame = metrics.waveformFrame
        speedButton.frame = metrics.speedFrame
        closeButton.frame = metrics.closeFrame
        closeView.frame = metrics.closeIconFrame
    }

    private func configureViews() {
        capsuleView.clipsToBounds = true
        capsuleView.layer.cornerCurve = .continuous
        addSubview(capsuleView)
        glassView.isUserInteractionEnabled = false
        glassView.clipsToBounds = true
        glassView.layer.cornerCurve = .continuous
        capsuleView.addSubview(glassView)
        let content = UIColor(Theme.colors.text)
        iconView.tintColor = content
        loadingRing.setTint(content)
        closeView.tintColor = content
        playButton.addSubview(iconView)
        playButton.addSubview(loadingRing)
        closeButton.addSubview(closeView)
        for view in [playButton, waveformView, speedButton, closeButton] {
            capsuleView.addSubview(view)
        }
        speedButton.setTitleColor(content, for: .normal)
        speedButton.titleLabel?.font = .systemFont(ofSize: 13, weight: .medium)
        speedButton.accessibilityLabel = String(localized: "Playback speed")
        playButton.accessibilityIdentifier = "voiceMiniPlayerPlayButton"
        speedButton.accessibilityIdentifier = "voiceMiniPlayerSpeedButton"
        closeButton.accessibilityIdentifier = "voiceMiniPlayerCloseButton"
        closeButton.accessibilityLabel = String(localized: "Close voice player")
    }

    private func configureControls() {
        playButton.addTarget(self, action: #selector(handlePlay), for: .touchUpInside)
        speedButton.addTarget(self, action: #selector(handleSpeed), for: .touchUpInside)
        closeButton.addTarget(self, action: #selector(handleClose), for: .touchUpInside)
    }

    private func show(animated: Bool) {
        isHidden = false
        guard animated else {
            alpha = 1
            transform = .identity
            return
        }
        alpha = 0
        transform = CGAffineTransform(translationX: 0, y: -6)
        UIView.animate(
            withDuration: 0.235,
            delay: 0,
            options: [.beginFromCurrentState, .allowUserInteraction]
        ) {
            self.alpha = 1
            self.transform = .identity
        }
    }

    private func hide(animated: Bool) {
        let finish = {
            guard !self.isShown else { return }
            self.isHidden = true
            self.transform = .identity
        }
        guard animated, !UIAccessibility.isReduceMotionEnabled else {
            alpha = 0
            finish()
            return
        }
        UIView.animate(
            withDuration: 0.2,
            delay: 0,
            options: [.beginFromCurrentState, .allowUserInteraction]
        ) {
            self.alpha = 0
            self.transform = CGAffineTransform(translationX: 0, y: -6)
        } completion: { _ in
            finish()
        }
    }

    @objc private func handleClose() {
        onClose?()
    }

    @objc private func handlePlay() {
        onPlayPause?()
    }

    @objc private func handleSpeed() {
        onSpeed?()
    }

    private static func speedText(_ rate: Float) -> String {
        String(format: "%gx", rate)
    }
}
