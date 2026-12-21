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
        var categoryID: Int?
    }

    enum Layout {
        case adaptive
        case fixed(columns: Int, rows: Int, spacing: CGFloat)
    }

    let segments: [Segment]
    var layout: Layout = .adaptive
    var selectedCategoryID: Int?
    var onSelectCategory: ((Int) -> Void)?

    @State private var gridSize: CGSize = .zero

    var body: some View {
        switch layout {
        case .adaptive:
            adaptiveCanvas
        case let .fixed(columns, rows, spacing):
            fixedGrid(columns: columns, rows: rows, spacing: spacing)
        }
    }

    private var adaptiveCanvas: some View {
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
                let segment = segment(at: Double(index) / Double(max(total, 1)), segments: normalized)
                context.fill(
                    Path(ellipseIn: CGRect(origin: origin, size: CGSize(width: dotSize, height: dotSize))),
                    with: .color(segment.color.opacity(dotOpacity(for: segment.categoryID)))
                )
            }
        }
        .accessibilityHidden(true)
    }

    private func fixedGrid(columns: Int, rows: Int, spacing: CGFloat) -> some View {
        let normalized = normalizedSegments
        let total = columns * rows
        return LazyVGrid(
            columns: Array(
                repeating: GridItem(.flexible(minimum: 0), spacing: spacing),
                count: columns
            ),
            spacing: spacing
        ) {
            ForEach(0 ..< total, id: \.self) { index in
                fixedGridDot(index: index, total: total, segments: normalized)
            }
        }
        .animation(
            .smooth(duration: SettingsLayout.storageCategoryAnimationDuration),
            value: selectedCategoryID
        )
        .onGeometryChange(for: CGSize.self) { $0.size } action: { gridSize = $0 }
        .contentShape(Rectangle())
        .gesture(SpatialTapGesture().onEnded { value in
            handleTap(at: value.location, segments: normalized)
        })
        .accessibilityHidden(true)
    }

    private func fixedGridDot(index: Int, total: Int, segments: [IndexedSegment]) -> some View {
        let segment = segment(at: Double(index) / Double(max(total, 1)), segments: segments)
        return Circle()
            .fill(segment.color)
            .opacity(dotOpacity(for: segment.categoryID))
            .aspectRatio(1, contentMode: .fit)
    }

    private var normalizedSegments: [IndexedSegment] {
        let total = segments.reduce(0) { $0 + max($1.share, 0) }
        guard total > 0 else {
            return [IndexedSegment(color: Theme.colors.primary.opacity(0.2), share: 1, categoryID: nil)]
        }
        return segments
            .filter { $0.share > 0 }
            .map {
                IndexedSegment(
                    color: $0.color,
                    share: max($0.share, 0) / total,
                    categoryID: $0.categoryID
                )
            }
    }

    private func dotOpacity(for categoryID: Int?) -> Double {
        guard let selectedCategoryID else { return 1 }
        return categoryID == selectedCategoryID ? 1 : SettingsLayout.storageDotsDimOpacity
    }

    private func handleTap(at location: CGPoint, segments: [IndexedSegment]) {
        guard let onSelectCategory,
              gridSize.width > 0,
              gridSize.height > 0,
              case let .fixed(columns, rows, spacing) = layout
        else { return }
        let cellWidth = (gridSize.width - CGFloat(columns - 1) * spacing) / CGFloat(columns)
        let cellHeight = (gridSize.height - CGFloat(rows - 1) * spacing) / CGFloat(rows)
        let column = min(max(Int(location.x / (cellWidth + spacing)), 0), columns - 1)
        let row = min(max(Int(location.y / (cellHeight + spacing)), 0), rows - 1)
        let index = row * columns + column
        let total = columns * rows
        let tapped = segment(at: Double(index) / Double(max(total, 1)), segments: segments)
        if let categoryID = tapped.categoryID {
            onSelectCategory(categoryID)
        }
    }

    private func segment(at position: Double, segments: [IndexedSegment]) -> IndexedSegment {
        var boundary = 0.0
        for segment in segments {
            boundary += segment.share
            if position < boundary {
                return segment
            }
        }
        return segments.last
            ?? IndexedSegment(color: Theme.colors.primary.opacity(0.2), share: 1, categoryID: nil)
    }

    private struct IndexedSegment {
        let color: Color
        let share: Double
        let categoryID: Int?
    }
}
