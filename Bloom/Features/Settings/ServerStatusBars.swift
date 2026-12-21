//
//  ServerStatusBars.swift
//  Bloom
//

import SwiftUI

/// Draws the latency bars in a single Canvas, fading older groups and animating new bars and shifts.
struct ServerStatusBars: View {
    let samples: [Int?]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appearProgress: CGFloat = 0
    @State private var previousSamples: [Int?] = []
    @State private var revealTarget = 0
    @State private var revealPhase: CGFloat = 0

    var body: some View {
        ServerStatusBarsCanvas(
            samples: samples,
            previousSamples: previousSamples,
            revealTarget: revealTarget,
            revealPhase: revealPhase,
            appearProgress: appearProgress
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            if reduceMotion {
                appearProgress = 1
            } else {
                withAnimation(.smooth(duration: 0.2)) {
                    appearProgress = 1
                }
            }
        }
        .onChange(of: samples) { old, new in
            guard old != new else { return }
            previousSamples = old
            revealTarget += 1
            if reduceMotion {
                revealPhase = CGFloat(revealTarget)
            } else {
                withAnimation(.smooth(duration: 0.2)) {
                    revealPhase = CGFloat(revealTarget)
                }
            }
        }
    }
}

private struct ServerStatusBarsCanvas: View, Animatable {
    let samples: [Int?]
    let previousSamples: [Int?]
    let revealTarget: Int
    var revealPhase: CGFloat
    var appearProgress: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(revealPhase, appearProgress) }
        set {
            revealPhase = newValue.first
            appearProgress = newValue.second
        }
    }

    var body: some View {
        Canvas { context, size in
            let spacing = SettingsLayout.serverBarSpacing
            let barWidth = SettingsLayout.serverBarWidth
            let pitch = barWidth + spacing
            let slotCount = max(Int((size.width + spacing) / pitch), 1)
            let visible = Array(samples.suffix(slotCount))
            let previousVisible = Array(previousSamples.suffix(slotCount))
            let sampleProgress = min(max(revealPhase - CGFloat(revealTarget - 1), 0), 1)
            let oldMaximum = max(previousVisible.compactMap { $0 }.max() ?? 0, 100)
            let newMaximum = max(visible.compactMap { $0 }.max() ?? 0, 100)
            let maximum = CGFloat(oldMaximum)
                + CGFloat(newMaximum - oldMaximum) * sampleProgress
            let totalWidth = CGFloat(slotCount) * barWidth + CGFloat(slotCount - 1) * spacing
            let startX = size.width - totalWidth
            let firstSlot = slotCount - visible.count
            let barCount = visible.compactMap { $0 }.count

            var barIndex = 0
            for (index, value) in visible.enumerated() {
                guard let latency = value else { continue }
                let isNewest = index == visible.count - 1
                let ratio = min(max(CGFloat(latency) / maximum, 0), 1)
                let progress = appearProgress * (isNewest ? sampleProgress : 1)
                let height = max(ratio * size.height, barWidth) * progress
                let shift = !isNewest ? pitch * (1 - sampleProgress) : 0
                let barX = startX + CGFloat(firstSlot + index) * pitch + shift
                let rect = CGRect(x: barX, y: size.height - height, width: barWidth, height: height)
                let path = Path(
                    roundedRect: rect,
                    cornerRadius: min(SettingsLayout.serverBarRadius, height / 2)
                )
                let fromRight = barCount - 1 - barIndex
                let groupOpacity = max(0.1, 1 - Double(fromRight / 4) * 0.1)
                context.opacity = groupOpacity * Double(progress)
                context.fill(path, with: .color(Theme.colors.primary))
                barIndex += 1
            }
        }
    }
}
