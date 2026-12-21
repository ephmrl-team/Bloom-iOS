//
//  LocalCacheCategoryRow.swift
//  Bloom
//

import BloomCore
import SwiftUI

/// One category row in the local cache list with its clear-selection checkmark.
struct LocalCacheCategoryRow: View {
    let category: LocalCacheCategory
    let bytes: Int64
    let total: Int64
    let isDimmed: Bool
    let isChecked: Bool
    let onToggle: () -> Void

    private var percent: Int {
        let share = total > 0 ? Double(bytes) / Double(total) : 0
        return Int((share * 100).rounded())
    }

    var body: some View {
        Button(action: onToggle) {
            HStack(spacing: SettingsLayout.rowIconSpacing) {
                checkBadge
                labels
                Spacer(minLength: Theme.spacing.sm)
                size
            }
            .padding(.horizontal, SettingsLayout.rowHorizontalInset)
            .frame(
                maxWidth: .infinity,
                minHeight: SettingsLayout.storageCategoryRowHeight,
                alignment: .leading
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(isDimmed ? SettingsLayout.storageCategoryDimOpacity : 1)
        .animation(.smooth(duration: SettingsLayout.storageCategoryAnimationDuration), value: isDimmed)
    }

    private var checkBadge: some View {
        ZStack {
            Circle()
                .fill(category.color)
                .modifier(RadialRevealMask(progress: isChecked ? 1 : 0))
            Circle()
                .strokeBorder(Theme.colors.border, lineWidth: SettingsLayout.storageCategoryBorderWidth)
            checkmark
        }
        .frame(
            width: SettingsLayout.storageCategoryBadgeSize,
            height: SettingsLayout.storageCategoryBadgeSize
        )
        .frame(width: SettingsLayout.badgeSize, height: SettingsLayout.badgeSize)
        .animation(.smooth(duration: SettingsLayout.storageCategoryAnimationDuration), value: isChecked)
    }

    private var checkmark: some View {
        Image("checkmark")
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(
                width: SettingsLayout.storageCategoryCheckSize,
                height: SettingsLayout.storageCategoryCheckSize
            )
            .foregroundStyle(Theme.colors.white)
            .mask(
                ChatStatusCheckShape()
                    .trim(from: 0, to: isChecked ? 1 : 0)
                    .stroke(
                        style: StrokeStyle(
                            lineWidth: SettingsLayout.storageCategoryCheckStroke,
                            lineCap: .round,
                            lineJoin: .round
                        )
                    )
            )
            .opacity(isChecked ? 1 : 0)
    }

    private var labels: some View {
        HStack(spacing: Theme.spacing.xs) {
            Text(verbatim: category.title)
                .font(.system(
                    size: SettingsLayout.storageCategoryFontSize,
                    weight: .medium,
                    design: .rounded
                ))
                .foregroundStyle(Theme.colors.text)

            Text(verbatim: "\(percent)%")
                .font(.system(
                    size: SettingsLayout.storageMetaFontSize,
                    weight: .medium,
                    design: .rounded
                ))
                .foregroundStyle(Theme.colors.secondaryText)
        }
    }

    private var size: some View {
        Text(StorageUsage.format(bytes))
            .font(.system(size: SettingsLayout.valueFontSize, weight: .regular, design: .rounded))
            .foregroundStyle(Theme.colors.secondaryText)
    }
}

private struct RadialRevealMask: ViewModifier, Animatable {
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        let radius = SettingsLayout.storageCategoryBadgeSize / 2
        let feather: CGFloat = 2
        let start = radius - progress * (radius + feather)
        content.mask(
            RadialGradient(
                stops: [
                    .init(color: .clear, location: 0),
                    .init(color: .white, location: 1),
                ],
                center: .center,
                startRadius: start,
                endRadius: start + feather
            )
        )
    }
}
