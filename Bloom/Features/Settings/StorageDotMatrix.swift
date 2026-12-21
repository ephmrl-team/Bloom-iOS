//
//  StorageDotMatrix.swift
//  Bloom
//

import SwiftUI

/// The colored dot matrix at the top of the storage hero card.
struct StorageDotMatrix: View {
    struct Segment {
        let color: Color
        let share: Double
    }

    let segments: [Segment]

    var body: some View {
        Canvas { context, size in
            let rows = SettingsLayout.storageDotRows
            let dotSize = SettingsLayout.storageDotSize
            let spacing = SettingsLayout.storageDotSpacing
            let columns = max(Int(size.width / (dotSize + spacing)), 1)
            let gridWidth = CGFloat(columns) * dotSize + CGFloat(columns - 1) * spacing
            let startX = (size.width - gridWidth) / 2
            let verticalPitch = rows > 1
                ? (size.height - dotSize) / CGFloat(rows - 1)
                : 0
            let total = rows * columns
            let normalized = normalizedSegments

            for index in 0 ..< total {
                let row = index / columns
                let column = index % columns
                let origin = CGPoint(
                    x: startX + CGFloat(column) * (dotSize + spacing),
                    y: CGFloat(row) * verticalPitch
                )
                let color = color(at: Double(index) / Double(max(total, 1)), segments: normalized)
                context.fill(
                    Path(ellipseIn: CGRect(origin: origin, size: CGSize(width: dotSize, height: dotSize))),
                    with: .color(color)
                )
            }
        }
        .accessibilityHidden(true)
    }

    private var normalizedSegments: [Segment] {
        let total = segments.reduce(0) { $0 + max($1.share, 0) }
        guard total > 0 else {
            return [Segment(color: Theme.colors.primary.opacity(0.2), share: 1)]
        }
        return segments
            .filter { $0.share > 0 }
            .map { Segment(color: $0.color, share: max($0.share, 0) / total) }
    }

    private func color(at position: Double, segments: [Segment]) -> Color {
        var boundary = 0.0
        for segment in segments {
            boundary += segment.share
            if position < boundary {
                return segment.color
            }
        }
        return segments.last?.color ?? Theme.colors.primary.opacity(0.2)
    }
}
