//
//  ChatVoiceSpeedButton.swift
//  Bloom
//

import SwiftUI
import UIKit

/// Tap-only playback speed control: 1x → 1.5x → 2x → 1x with a simple opacity crossfade.
final class ChatVoiceSpeedButton: UIControl {
    private let label = UILabel()
    private let speeds = ChatVoicePlayer.speeds
    private var selectedIndex = 0
    private var isAnimating = false

    var onSelect: ((Float) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        clipsToBounds = true
        label.font = Self.font
        label.textColor = UIColor(Theme.colors.text)
        label.textAlignment = .center
        label.isUserInteractionEnabled = false
        label.text = text(for: speeds[selectedIndex])
        addSubview(label)
        addTarget(self, action: #selector(handleTap), for: .touchUpInside)
        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = String(localized: "Playback speed")
        updateAccessibilityValue()
    }

    required init?(coder: NSCoder) {
        nil
    }

    func setRate(_ rate: Float) {
        guard let index = speeds.firstIndex(where: { abs($0 - rate) < 0.001 }) else { return }
        selectedIndex = index
        label.text = text(for: speeds[index])
        label.alpha = 1
        updateAccessibilityValue()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        label.frame = bounds
    }

    @objc private func handleTap() {
        guard speeds.count > 1 else { return }
        selectedIndex = (selectedIndex + 1) % speeds.count
        let newText = text(for: speeds[selectedIndex])
        updateAccessibilityValue()
        onSelect?(speeds[selectedIndex])
        guard !UIAccessibility.isReduceMotionEnabled else {
            label.text = newText
            label.alpha = 1
            return
        }
        UIView.transition(
            with: label,
            duration: 0.2,
            options: [.transitionCrossDissolve, .beginFromCurrentState, .allowUserInteraction]
        ) {
            self.label.text = newText
        }
    }

    private func text(for rate: Float) -> String {
        rate == rate.rounded() ? "\(Int(rate))x" : "\(rate)x"
    }

    private func updateAccessibilityValue() {
        accessibilityValue = text(for: speeds[selectedIndex])
    }

    private static let font = ChatBubbleLayout.rounded(size: 15, weight: .medium)
}
