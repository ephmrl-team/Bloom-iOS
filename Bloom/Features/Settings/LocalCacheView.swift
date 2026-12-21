//
//  LocalCacheView.swift
//  Bloom
//

import BloomCore
import SwiftUI

/// Local cache: measured app storage broken into Chats, Documents, Media and Cache.
struct LocalCacheView: View {
    @State private var usage: StorageUsage?
    @State private var isClearDialogPresented = false
    @State private var isClearing = false

    private var current: StorageUsage {
        usage ?? StorageUsage()
    }

    private var categories: [Category] {
        let value = current
        return [
            Category(title: "Chats", bytes: value.chats, color: Theme.colors.primary),
            Category(title: "Documents", bytes: value.documents, color: Theme.colors.yellow),
            Category(title: "Media", bytes: value.media, color: Theme.colors.red),
            Category(title: "Cache", bytes: value.cache, color: Theme.colors.accentGreen),
        ]
    }

    private var percent: Int {
        Int((current.deviceUsageFraction * 100).rounded())
    }

    private var progressTitle: String {
        String(
            format: String(localized: "Bloom uses %lld%% of your device storage"),
            percent
        )
    }

    private var heroSegments: [StorageDotMatrix.Segment] {
        guard current.total > 0 else {
            return [StorageDotMatrix.Segment(color: Theme.colors.primary.opacity(0.2), share: 1)]
        }
        return categories.map {
            StorageDotMatrix.Segment(color: $0.color, share: Double($0.bytes) / Double(current.total))
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                StorageHeroCard(
                    total: current.formattedTotal,
                    caption: "In use by Bloom",
                    segments: heroSegments
                )

                StorageProgressCard(
                    title: progressTitle,
                    fraction: current.deviceUsageFraction,
                    inUse: current.formattedTotal,
                    freeLeft: StorageUsage.format(current.deviceAvailable)
                )
                .padding(.top, SettingsLayout.sectionSpacing)

                Text("Used storage")
                    .font(.system(size: SettingsLayout.rowFontSize, weight: .semibold, design: .rounded))
                    .foregroundStyle(Theme.colors.secondaryText)
                    .padding(.horizontal, SettingsLayout.captionInset)
                    .padding(.top, SettingsLayout.sectionSpacing)

                categoryCard
                    .padding(.top, SettingsLayout.captionSpacing)
            }
            .padding(.horizontal, Theme.spacing.lg)
            .padding(.vertical, SettingsLayout.topContentMargin)
        }
        .scrollIndicators(.hidden)
        .background(Theme.colors.settingsBackground)
        .scrollEdgeEffectHidden(true, for: .all)
        .toolbarTitle("Local cache")
        .topVariableBlur(color: Theme.colors.settingsBackground)
        .task { usage = await StorageUsageReader.read() }
        .confirmationDialog(
            "Clear all cache?",
            isPresented: $isClearDialogPresented,
            titleVisibility: .visible
        ) {
            Button("Clear", role: .destructive) {
                Task { await clear() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Cached files can be recreated by the app.")
        }
    }

    private var categoryCard: some View {
        VStack(spacing: 0) {
            ForEach(Array(categories.enumerated()), id: \.offset) { _, category in
                categoryRow(category)
                cardDivider
            }
            clearButton
        }
        .background(
            Theme.colors.settingsCard,
            in: RoundedRectangle(cornerRadius: Theme.radius.xl, style: .continuous)
        )
    }

    private var cardDivider: some View {
        Rectangle()
            .fill(Theme.colors.border)
            .frame(height: 1)
            .padding(.horizontal, SettingsLayout.rowHorizontalInset)
    }

    private func categoryRow(_ category: Category) -> some View {
        let share = current.total > 0 ? Double(category.bytes) / Double(current.total) : 0
        let rowPercent = Int((share * 100).rounded())

        return HStack(spacing: Theme.spacing.md) {
            categoryBadge(category.color)
            categoryLabels(category.title, percent: rowPercent)
            Spacer(minLength: Theme.spacing.sm)
            categorySize(category.bytes)
        }
        .padding(.horizontal, SettingsLayout.rowHorizontalInset)
        .frame(height: SettingsLayout.keyRowHeight)
    }

    private func categoryBadge(_ color: Color) -> some View {
        Circle()
            .fill(color)
            .frame(
                width: SettingsLayout.storageCategoryDotSize + 12,
                height: SettingsLayout.storageCategoryDotSize + 12
            )
            .overlay {
                Image("checkmark")
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 10, height: 10)
                    .foregroundStyle(Theme.colors.white)
            }
    }

    private func categoryLabels(_ title: LocalizedStringKey, percent: Int) -> some View {
        HStack(spacing: Theme.spacing.xs) {
            Text(title)
                .font(.system(
                    size: SettingsLayout.storageCategoryFontSize,
                    weight: .medium,
                    design: .rounded
                ))
                .foregroundStyle(Theme.colors.text)

            Text(verbatim: "\(percent)%")
                .font(.system(size: SettingsLayout.storageMetaFontSize, weight: .regular, design: .rounded))
                .foregroundStyle(Theme.colors.secondaryText)
        }
    }

    private func categorySize(_ bytes: Int64) -> some View {
        Text(StorageUsage.format(bytes))
            .font(.system(size: SettingsLayout.valueFontSize, weight: .regular, design: .rounded))
            .foregroundStyle(Theme.colors.secondaryText)
    }

    private var clearButton: some View {
        Button {
            isClearDialogPresented = true
        } label: {
            HStack(spacing: Theme.spacing.xs) {
                Text("Clear all cache")
                    .font(.system(
                        size: SettingsLayout.storageActionFontSize,
                        weight: .semibold,
                        design: .rounded
                    ))
                    .foregroundStyle(Theme.colors.text)
                Text(current.formattedCache)
                    .font(.system(
                        size: SettingsLayout.storageActionFontSize,
                        weight: .regular,
                        design: .rounded
                    ))
                    .foregroundStyle(Theme.colors.secondaryText)
            }
            .frame(maxWidth: .infinity)
            .frame(height: SettingsLayout.storageActionHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(current.cache == 0 || isClearing)
    }

    private func clear() async {
        isClearing = true
        await StorageUsageReader.clearCache()
        usage = await StorageUsageReader.read()
        isClearing = false
    }

    private struct Category {
        let title: LocalizedStringKey
        let bytes: Int64
        let color: Color
    }
}

#if DEBUG
    #Preview {
        NavigationStack {
            LocalCacheView()
        }
    }
#endif
