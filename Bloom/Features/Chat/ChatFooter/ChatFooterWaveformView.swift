//
//  ChatFooterWaveformView.swift
//  Bloom
//
//  Created by Аскольд on 16.08.2026.
//

import BlurSwiftUI
import BlurUIKit
import SwiftUI

struct ChatFooterWaveformView: View, Animatable {
    private struct Layout {
        let step: CGFloat
        let originX: CGFloat
        let centerY: CGFloat
        let totalWidth: CGFloat
        let placeholderCount: Int
        let values: [CGFloat]

        init(size: CGSize, samples: [AudioSample], barWidth: CGFloat, barSpacing: CGFloat, fitsAll: Bool) {
            let count = max(1, Int((size.width + barSpacing) / (barWidth + barSpacing)))
            if count > 1 {
                step = (size.width - barWidth) / CGFloat(count - 1)
                originX = 0
                totalWidth = size.width
            } else {
                step = 0
                originX = (size.width - barWidth) / 2
                totalWidth = barWidth
            }
            centerY = size.height / 2
            if fitsAll {
                if samples.isEmpty {
                    values = []
                    placeholderCount = count
                } else {
                    values = Self.resample(samples, to: count)
                    placeholderCount = 0
                }
            } else {
                let visible = samples.suffix(count).map(\.value)
                values = visible
                placeholderCount = max(0, count - visible.count)
            }
        }

        private static func resample(_ samples: [AudioSample], to count: Int) -> [CGFloat] {
            guard samples.count >= count else {
                return (0 ..< count).map { index in
                    let position = (Double(index) + 0.5) * Double(samples.count) / Double(count)
                    return samples[min(samples.count - 1, Int(position))].value
                }
            }
            return (0 ..< count).map { index in
                let start = index * samples.count / count
                let end = min(samples.count, max(start + 1, (index + 1) * samples.count / count))
                let sum = samples[start ..< end].reduce(CGFloat.zero) { $0 + $1.value }
                return sum / CGFloat(end - start)
            }
        }
    }

    var samples: [AudioSample]
    var waveColor: Color = Theme.colors.red
    var playedColor: Color?
    var playbackProgress: Double = 0
    var trimStart: Double = 0
    var trimEnd: Double = 1
    var showsTrimHandles: Bool = false
    var showsGlow: Bool = true
    var barWidth: CGFloat = 2
    var barSpacing: CGFloat = 2
    var minBarHeight: CGFloat = 6
    var maxBarHeight: CGFloat = 36
    var fitsAll: Bool = false
    var fadesLeadingEdge: Bool = true

    var animatableData: Double {
        get { playbackProgress }
        set { playbackProgress = newValue }
    }

    var body: some View {
        if fadesLeadingEdge {
            canvas
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0.0),
                            .init(color: .black, location: 0.235),
                            .init(color: .black, location: 1.0),
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .overlay(alignment: .leading) {
                    VariableBlur(direction: .left)
                        .maximumBlurRadius(1)
                        .passesTouchesThrough(true)
                        .dimmingTintColor(.clear)
                        .frame(width: 54)
                        .frame(maxHeight: .infinity)
                }
        } else {
            canvas
        }
    }

    private var canvas: some View {
        Canvas { context, size in
            draw(in: &context, size: size)
        }
    }

    private func draw(in context: inout GraphicsContext, size: CGSize) {
        let layout = Layout(
            size: size,
            samples: samples,
            barWidth: barWidth,
            barSpacing: barSpacing,
            fitsAll: fitsAll
        )
        drawPlaceholders(layout, in: &context)
        guard !layout.values.isEmpty else { return }
        let active = barsPath(layout, insideSelection: true)
        let dimmed = barsPath(layout, insideSelection: false)
        if showsGlow {
            context.drawLayer { layer in
                layer.addFilter(.blur(radius: 6))
                layer.opacity = 0.45
                layer.fill(active, with: .color(waveColor))
            }
        }
        if !dimmed.isEmpty {
            context.fill(dimmed, with: .color(waveColor.opacity(0.25)))
        }
        context.fill(active, with: .color(waveColor))
        if let playedColor, playbackProgress > 0 {
            drawPlayed(in: &context, layout: layout, color: playedColor)
        }
    }

    private func drawPlayed(in context: inout GraphicsContext, layout: Layout, color: Color) {
        let count = Double(layout.values.count)
        let start = trimStart * count
        let end = (trimStart + min(max(playbackProgress, 0), 1) * (trimEnd - trimStart)) * count
        for (index, value) in layout.values.enumerated() {
            let center = Double(index) + 0.5
            guard center >= start, center <= end else { continue }
            let rect = barRect(layout, index: index, value: value)
            let fraction = min(max(end - Double(index), 0), 1)
            for piece in clippedBarRects(rect, layout: layout) {
                let path = Path(roundedRect: piece, cornerRadius: min(barWidth, piece.width) / 2)
                context.fill(path, with: .color(color.opacity(fraction)))
            }
        }
    }

    private func drawPlaceholders(_ layout: Layout, in context: inout GraphicsContext) {
        guard layout.placeholderCount > 0 else { return }
        var placeholders = Path()
        for slot in 0 ..< layout.placeholderCount {
            let rect = CGRect(
                x: layout.originX + CGFloat(slot) * layout.step,
                y: layout.centerY - minBarHeight / 2,
                width: barWidth,
                height: minBarHeight
            )
            placeholders.addPath(Path(roundedRect: rect, cornerRadius: barWidth / 2))
        }
        context.fill(placeholders, with: .color(waveColor.opacity(0.5)))
    }

    private func barsPath(_ layout: Layout, insideSelection: Bool) -> Path {
        var bars = Path()
        for (index, value) in layout.values.enumerated() {
            let fraction = (Double(index) + 0.5) / Double(layout.values.count)
            let inside = fraction >= trimStart && fraction <= trimEnd
            guard inside == insideSelection else { continue }
            let rect = barRect(layout, index: index, value: value)
            for piece in clippedBarRects(rect, layout: layout) {
                bars.addPath(Path(roundedRect: piece, cornerRadius: min(barWidth, piece.width) / 2))
            }
        }
        return bars
    }

    /// Clips bars 4 pt away from each trim handle instead of dropping whole bars.
    private func clippedBarRects(_ rect: CGRect, layout: Layout) -> [CGRect] {
        guard showsTrimHandles else { return [rect] }
        let usable = max(layout.totalWidth - 12, 1)
        let halfExclusion: CGFloat = 1.5 + 3
        var pieces = [rect]
        for fraction in [trimStart, trimEnd] {
            let center = 6 + CGFloat(fraction) * usable
            let zone: (CGFloat, CGFloat) = (center - halfExclusion, center + halfExclusion)
            pieces = pieces.flatMap { clip($0, zone: zone) }
        }
        return pieces
    }

    private func clip(_ rect: CGRect, zone: (CGFloat, CGFloat)) -> [CGRect] {
        guard rect.maxX > zone.0, rect.minX < zone.1 else { return [rect] }
        var result: [CGRect] = []
        if rect.minX < zone.0 {
            result.append(CGRect(x: rect.minX, y: rect.minY, width: zone.0 - rect.minX, height: rect.height))
        }
        if rect.maxX > zone.1 {
            result.append(CGRect(x: zone.1, y: rect.minY, width: rect.maxX - zone.1, height: rect.height))
        }
        return result.filter { $0.width > 0.01 }
    }

    private func barRect(_ layout: Layout, index: Int, value: CGFloat) -> CGRect {
        let height = max(minBarHeight, value * maxBarHeight)
        return CGRect(
            x: layout.originX + CGFloat(layout.placeholderCount + index) * layout.step,
            y: layout.centerY - height / 2,
            width: barWidth,
            height: height
        )
    }
}
