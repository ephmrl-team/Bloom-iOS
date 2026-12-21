//
//  StorageHeroCard.swift
//  Bloom
//

import SwiftUI

/// The storage summary card: the dot matrix over a faint logo backdrop, then total and caption.
struct StorageHeroCard: View {
    let total: String
    let caption: LocalizedStringKey
    let segments: [StorageDotMatrix.Segment]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                PhraseBackdropView(icon: "logo", opacity: 0.04)
                StorageDotMatrix(segments: segments)
                    .padding(.horizontal, Theme.spacing.lg)
                    .padding(.vertical, Theme.spacing.md)
            }
            .frame(height: SettingsLayout.storageHeroHeight)

            Rectangle()
                .fill(Theme.colors.border)
                .frame(height: 1)

            VStack(alignment: .leading, spacing: Theme.spacing.xxs) {
                Text(total)
                    .font(.system(
                        size: SettingsLayout.storageHeroTotalFontSize,
                        weight: .bold,
                        design: .rounded
                    ))
                    .foregroundStyle(Theme.colors.text)
                    .contentTransition(.numericText())

                Text(caption)
                    .font(.system(
                        size: SettingsLayout.storageHeroCaptionFontSize,
                        weight: .medium,
                        design: .rounded
                    ))
                    .foregroundStyle(Theme.colors.secondaryText)
            }
            .padding(.horizontal, Theme.spacing.lg)
            .padding(.top, Theme.spacing.md)
            .padding(.bottom, Theme.spacing.lg)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Theme.colors.settingsCard,
            in: RoundedRectangle(cornerRadius: Theme.radius.xl, style: .continuous)
        )
    }
}
