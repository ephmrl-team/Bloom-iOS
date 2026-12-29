//
//  ChatVoiceWaveformView.swift
//  Bloom
//

import SwiftUI
import UIKit

/// Draws the stored waveform of a voice message, filling it left to right as it plays.
final class ChatVoiceWaveformView: UIView {
    private let barWidth: CGFloat = 2
    private let barSpacing: CGFloat = 2
    private let minBarHeight: CGFloat = 3
    private let maxBarHeight: CGFloat = 22
    private var samples: [CGFloat] = []
    private var baseColor = UIColor(Theme.colors.secondaryText).withAlphaComponent(0.45)
    private var playedColor = UIColor(Theme.colors.text)

    var progress: Double = 0 {
        didSet {
            guard progress != oldValue else { return }
            setNeedsDisplay()
        }
    }

    func configure(waveform: Data?, isOutgoing: Bool, accent: AppAccent) {
        samples = Self.normalized(waveform)
        if isOutgoing {
            let content = UIColor(accent.contentColor)
            baseColor = content.withAlphaComponent(0.4)
            playedColor = content
        } else {
            baseColor = UIColor(Theme.colors.secondaryText).withAlphaComponent(0.45)
            playedColor = UIColor(Theme.colors.text)
        }
        setNeedsDisplay()
    }

    override func draw(_ rect: CGRect) {
        let count = max(1, Int((rect.width + barSpacing) / (barWidth + barSpacing)))
        let values = Self.resample(samples, to: count)
        let step = count > 1 ? (rect.width - barWidth) / CGFloat(count - 1) : 0
        let centerY = rect.midY
        for (index, value) in values.enumerated() {
            let height = max(minBarHeight, value * maxBarHeight)
            let barRect = CGRect(
                x: CGFloat(index) * step,
                y: centerY - height / 2,
                width: barWidth,
                height: height
            )
            let path = UIBezierPath(roundedRect: barRect, cornerRadius: barWidth / 2)
            let filled = progress > 0 && Double(index) < progress * Double(count)
            (filled ? playedColor : baseColor).setFill()
            path.fill()
        }
    }

    private static func normalized(_ data: Data?) -> [CGFloat] {
        guard let data, !data.isEmpty else {
            return Array(repeating: 0.35, count: 32)
        }
        return data.map { CGFloat($0) / 255 }
    }

    private static func resample(_ samples: [CGFloat], to count: Int) -> [CGFloat] {
        guard count > 0 else { return [] }
        guard samples.count >= count else {
            return (0 ..< count).map { index in
                let position = (Double(index) + 0.5) * Double(samples.count) / Double(count)
                return samples[min(samples.count - 1, Int(position))]
            }
        }
        return (0 ..< count).map { index in
            let start = index * samples.count / count
            let end = min(samples.count, max(start + 1, (index + 1) * samples.count / count))
            let sum = samples[start ..< end].reduce(CGFloat.zero, +)
            return sum / CGFloat(end - start)
        }
    }
}
