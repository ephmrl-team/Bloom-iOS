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
                SelectionCheckbox(isChecked: isChecked, tint: category.color)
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
