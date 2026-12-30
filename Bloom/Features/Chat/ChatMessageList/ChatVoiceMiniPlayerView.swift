//
//  ChatVoiceMiniPlayerView.swift
//  Bloom
//

import BloomCore
import CoreImage
import SwiftUI
import UIKit

/// Inset glass player under the toolbar: play/pause, waveform, speed and close controls.
final class ChatVoiceMiniPlayerView: UIView {
    static let height: CGFloat = 44
    static let topOffset: CGFloat = Theme.spacing.xs
    static let totalHeight: CGFloat = height + topOffset

    private let capsuleView = UIView()
    private let glassView = UIVisualEffectView(effect: ChatGlassEffect.regular)
    private let playButton = UIButton(type: .system)
    private let iconView = ChatBlurReplaceIconView(iconName: "play", iconSize: 24)
    private let loadingRing = ChatVoiceLoadingRingView()
    private let waveformView = ChatVoiceWaveformView()
    private let speedButton = ChatVoiceSpeedButton()
    private let closeButton = UIButton(type: .system)
    private let closeView = ChatBlurReplaceIconView(iconName: "x.mark", iconSize: 18)
    private var configuredKey = ""
    private var configuredGlass = ""
    private var isShown = false
    var blurOverlay: UIImageView?
    var blurLink: CADisplayLink?
    var blurStart: CFTimeInterval = 0
    var sharpSnapshot: CIImage?
    let ciContext = CIContext(options: [.cacheIntermediates: true])

    var onPlayPause: (() -> Void)?
    var onSelectSpeed: ((Float) -> Void)?
    var onSeek: ((Double) -> Void)?
    var onClose: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        clipsToBounds = false
        isHidden = true
        alpha = 0
        ChatBlurIconRenderer.preload(["play", "pause", "x.mark"])
        configureViews()
        configureControls()
        waveformView.onSeek = { [weak self] progress in self?.onSeek?(progress) }
        speedButton.onSelect = { [weak self] rate in self?.onSelectSpeed?(rate) }
    }

    required init?(coder: NSCoder) {
        nil
    }

    var capsuleFrame: CGRect {
        ChatVoiceMiniPlayerMetrics(bounds: bounds).capsuleFrame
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
        speedButton.setRate(rate)
    }

    func setVisible(_ visible: Bool, animated: Bool) {
        guard visible != isShown else { return }
        isShown = visible
        isUserInteractionEnabled = visible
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
        playButton.accessibilityIdentifier = "voiceMiniPlayerPlayButton"
        speedButton.accessibilityIdentifier = "voiceMiniPlayerSpeedButton"
        closeButton.accessibilityIdentifier = "voiceMiniPlayerCloseButton"
        closeButton.accessibilityLabel = String(localized: "Close voice player")
    }

    private func configureControls() {
        playButton.addTarget(self, action: #selector(handlePlay), for: .touchUpInside)
        closeButton.addTarget(self, action: #selector(handleClose), for: .touchUpInside)
    }

    private func show(animated: Bool) {
        let wasHidden = isHidden
        cancelBlurAnimation()
        isHidden = false
        if !animated || UIAccessibility.isReduceMotionEnabled {
            alpha = 1
            return
        }
        if wasHidden {
            alpha = 0
        }
        UIView.animate(
            withDuration: ChatVoiceMotion.duration,
            delay: 0,
            options: [.curveEaseInOut, .beginFromCurrentState, .allowUserInteraction]
        ) {
            self.alpha = 1
        }
    }

    private func hide(animated: Bool) {
        guard animated, !UIAccessibility.isReduceMotionEnabled else {
            cancelBlurAnimation()
            alpha = 0
            isHidden = true
            return
        }
        guard startBlurHide() else {
            fadeOut()
            return
        }
    }

    private func fadeOut() {
        UIView.animate(
            withDuration: ChatVoiceMotion.duration,
            delay: 0,
            options: [.curveEaseInOut, .beginFromCurrentState, .allowUserInteraction]
        ) {
            self.alpha = 0
        } completion: { _ in
            guard !self.isShown else { return }
            self.isHidden = true
        }
    }

    @objc private func handlePlay() {
        onPlayPause?()
    }

    @objc private func handleClose() {
        onClose?()
    }
}
