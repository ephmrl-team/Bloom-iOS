//
//  StorageProgressCard.swift
//  Bloom
//

import SwiftUI

/// The usage bar card shared by Local cache and Cloud storage.
struct StorageProgressCard: View {
    let title: String
    let fraction: Double
    let inUse: String
    let freeLeft: String

    private var clampedFraction: Double {
        min(max(fraction, 0), 1)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.system(
                    size: SettingsLayout.storageProgressFontSize,
                    weight: .semibold,
                    design: .rounded
                ))
                .foregroundStyle(Theme.colors.secondaryText)
                .padding(.bottom, Theme.spacing.lg)

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Theme.colors.settingsBackground)

                    Capsule()
                        .fill(Theme.colors.primary)
                        .frame(width: barWidth(available: proxy.size.width))
                }
            }
            .frame(height: SettingsLayout.storageProgressHeight)

            HStack(spacing: Theme.spacing.sm) {
                meta("In use: \(inUse)")
                Spacer(minLength: Theme.spacing.sm)
                meta("Free left: \(freeLeft)")
            }
            .padding(.top, Theme.spacing.md)
        }
        .padding(Theme.spacing.lg)
        .background(
            Theme.colors.settingsCard,
            in: RoundedRectangle(cornerRadius: Theme.radius.xl, style: .continuous)
        )
    }

    private func meta(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(.system(size: SettingsLayout.storageMetaFontSize, weight: .medium, design: .rounded))
            .foregroundStyle(Theme.colors.secondaryText)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }

    private func barWidth(available: CGFloat) -> CGFloat {
        guard clampedFraction > 0 else { return 0 }
        return max(available * clampedFraction, SettingsLayout.storageProgressHeight)
    }
}
