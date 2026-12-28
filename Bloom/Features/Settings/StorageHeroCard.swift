//
//  StorageHeroCard.swift
//  Bloom
//

import SwiftUI

/// The storage summary card: the dot matrix over a faint icon backdrop, then total and caption.
struct StorageHeroCard: View {
    enum Style {
        case cloud
        case localCache

        var backdropIcon: String {
            switch self {
            case .cloud: "cloud"
            case .localCache: "chart.pie"
            }
        }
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
            footer
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.colors.settingsCard)
        .clipShape(shape)
        .overlay {
            shape.strokeBorder(Theme.colors.sectionForeground, lineWidth: 1)
        }
    }

    private var topBlock: some View {
        ZStack {
            Theme.colors.settingsBackground
            PhraseBackdropView(icon: style.backdropIcon)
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

    private var footer: some View {
        VStack(alignment: .leading, spacing: Theme.spacing.xs) {
            Text(total)
                .font(.system(
                    size: SettingsLayout.storageHeroCompactTotalFontSize,
                    weight: .bold,
                    design: .rounded
                ))
                .foregroundStyle(Theme.colors.text)
                .contentTransition(.numericText())
                .animation(.smooth(duration: 0.3), value: total)

            emphasizedCaption(
                baseFont: .system(
                    size: SettingsLayout.storageHeroCaptionFontSize,
                    weight: .medium,
                    design: .rounded
                )
            )
            .foregroundStyle(Theme.colors.secondaryText)
        }
        .padding(.horizontal, Theme.spacing.lg)
        .padding(.top, Theme.spacing.md)
        .padding(.bottom, Theme.spacing.lg)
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
