//
//  ChatPresenceWaveform.swift
//  Bloom
//

import SwiftUI

/// Compact square waveform that animates next to the "Recording voice" presence title.
struct ChatPresenceWaveform: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var color: Color = Theme.colors.secondaryText

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { timeline in
            Canvas { context, size in
                let time = reduceMotion ? 0.7 : timeline.date.timeIntervalSinceReferenceDate
                let count = 4
                let barWidth: CGFloat = 2
                let spacing: CGFloat = 2
                for index in 0 ..< count {
                    let phase = Double(index) * 1.15
                    let wave = 0.5 + 0.5 * sin(time * 3.1 + phase + sin(time * 1.7 + phase * 0.6))
                    let height = max(3, size.height * CGFloat(0.28 + 0.72 * wave))
                    let rect = CGRect(
                        x: CGFloat(index) * (barWidth + spacing),
                        y: (size.height - height) / 2,
                        width: barWidth,
                        height: height
                    )
                    context.fill(Path(roundedRect: rect, cornerRadius: barWidth / 2), with: .color(color))
                }
            }
        }
        .frame(width: 14, height: 14)
        .accessibilityHidden(true)
    }
}
