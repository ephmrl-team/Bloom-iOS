//
//  StorageHeroCard.swift
//  Bloom
//

import SwiftUI

/// The storage summary card: the dot matrix over a faint logo backdrop, then total and caption.
struct StorageHeroCard: View {
    enum Style {
        case cloud
        case localCache
    }

    let total: String
    let caption: String
    let segments: [StorageDotMatrix.Segment]
    var style: Style = .cloud
    var selectedCategoryID: Int?
    var onSelectCategory: ((Int) -> Void)?

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Theme.radius.xl, style: .continuous)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            topBlock

            if style != .localCache {
                Rectangle()
                    .fill(Theme.colors.border)
                    .frame(height: 1)
            }

            footer
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.colors.settingsCard)
        .clipShape(shape)
        .overlay {
            if style == .localCache {
                shape.strokeBorder(Theme.colors.sectionForeground, lineWidth: 1)
            }
        }
    }

    @ViewBuilder private var topBlock: some View {
        switch style {
        case .cloud:
            ZStack {
                PhraseBackdropView(icon: "logo", opacity: 0.04)
                StorageDotMatrix(segments: segments)
                    .padding(.horizontal, Theme.spacing.lg)
                    .padding(.vertical, Theme.spacing.md)
            }
            .frame(height: SettingsLayout.storageHeroHeight)
        case .localCache:
            ZStack {
                Theme.colors.settingsBackground
                PhraseBackdropView(icon: "chart.pie")
                StorageDotMatrix(
                    segments: segments,
                    layout: .fixed(
                        columns: SettingsLayout.storageDotsColumns,
                        rows: SettingsLayout.storageDotsRows,
                        spacing: SettingsLayout.storageDotsSpacing
                    ),
                    selectedCategoryID: selectedCategoryID,
                    onSelectCategory: onSelectCategory
                )
                .padding(SettingsLayout.storageDotsInset)
            }
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: style == .localCache ? Theme.spacing.xs : Theme.spacing.xxs) {
            Text(total)
                .font(.system(
                    size: style == .localCache
                        ? SettingsLayout.storageHeroCompactTotalFontSize
                        : SettingsLayout.storageHeroTotalFontSize,
                    weight: .bold,
                    design: .rounded
                ))
                .foregroundStyle(Theme.colors.text)
                .contentTransition(.numericText())
                .animation(.smooth(duration: 0.3), value: total)

            captionView
        }
        .padding(.horizontal, Theme.spacing.lg)
        .padding(.top, Theme.spacing.md)
        .padding(.bottom, Theme.spacing.lg)
    }

    @ViewBuilder private var captionView: some View {
        let baseFont = Font.system(
            size: SettingsLayout.storageHeroCaptionFontSize,
            weight: .medium,
            design: .rounded
        )
        if style == .localCache {
            emphasizedCaption(baseFont: baseFont)
                .foregroundStyle(Theme.colors.secondaryText)
        } else {
            Text(verbatim: caption)
                .font(baseFont)
                .foregroundStyle(Theme.colors.secondaryText)
        }
    }

    private func emphasizedCaption(baseFont: Font) -> Text {
        let words = caption.split(separator: " ")
        guard let lastWord = words.last, words.count > 1 else {
            return Text(verbatim: caption).font(baseFont)
        }
        var attributed = AttributedString(words.dropLast().joined(separator: " ") + " ")
        attributed.font = baseFont
        var last = AttributedString(String(lastWord))
        last.font = .system(
            size: SettingsLayout.storageHeroCaptionFontSize,
            weight: .bold,
            design: .rounded
        )
        attributed.append(last)
        return Text(attributed)
    }
}
