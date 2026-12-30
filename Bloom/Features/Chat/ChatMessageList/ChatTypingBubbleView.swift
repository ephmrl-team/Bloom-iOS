//
//  ChatTypingBubbleView.swift
//  Bloom
//

import SwiftUI
import UIKit

/// The incoming bubble shown while the peer is typing.
final class ChatTypingBubbleView: UIView {
    private let dots = ChatTypingDotsView()
    private let waveform = ChatRecordingWaveformView(
        barCount: 8,
        barWidth: 2,
        spacing: 2,
        maxBarHeight: 22,
        color: UIColor(Theme.colors.secondaryText)
    )
    private var isRecording = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor(Theme.colors.secondaryBackground)
        layer.cornerCurve = .continuous
        isUserInteractionEnabled = false
        isAccessibilityElement = true
        accessibilityLabel = String(localized: "typing…")
        addSubview(dots)
        waveform.isHidden = true
        addSubview(waveform)
    }

    required init?(coder: NSCoder) {
        nil
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.cornerRadius = min(ChatBubbleLayout.cornerRadius, min(bounds.width, bounds.height) / 2)
        dots.frame = bounds
        let inset = Theme.spacing.lg
        let height: CGFloat = 22
        waveform.frame = CGRect(
            x: inset,
            y: (bounds.height - height) / 2,
            width: max(0, bounds.width - inset * 2),
            height: height
        )
    }

    func setMode(recording: Bool) {
        guard recording != isRecording else { return }
        isRecording = recording
        dots.isHidden = recording
        waveform.isHidden = !recording
        accessibilityLabel = recording
            ? String(localized: "Recording voice")
            : String(localized: "typing…")
        if recording {
            dots.stop()
        } else {
            waveform.stop()
        }
    }

    func start() {
        if isRecording {
            waveform.start()
        } else {
            dots.start()
        }
    }

    func stop() {
        dots.stop()
        waveform.stop()
    }
}
