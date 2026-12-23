//
//  LocalCacheView.swift
//  Bloom
//

import BloomCore
import SwiftUI

/// Local cache: measured app storage broken into Chats, Documents, Photos and Videos.
struct LocalCacheView: View {
    @State private var usage: StorageUsage?
    @State private var isClearDialogPresented = false
    @State private var isClearing = false
    @State private var selectedCategory: LocalCacheCategory?
    @State private var clearSelection = Set(LocalCacheCategory.allCases)

    private var current: StorageUsage {
        usage ?? StorageUsage()
    }

    private var totalBytes: Int64 {
        current.total
    }

    private var usageFraction: Double {
        guard current.deviceCapacity > 0 else { return 0 }
        return min(max(Double(totalBytes) / Double(current.deviceCapacity), 0), 1)
    }

    private var percent: Int {
        Int((usageFraction * 100).rounded())
    }

    private var progressTitle: String {
        String(
            format: String(localized: "Bloom uses %lld%% of your device storage"),
            percent
        )
    }

    private var heroSegments: [StorageDotMatrix.Segment] {
        guard totalBytes > 0 else {
            return [StorageDotMatrix.Segment(color: Theme.colors.primary.opacity(0.2), share: 1)]
        }
        return LocalCacheCategory.allCases.map {
            StorageDotMatrix.Segment(
                color: $0.color,
                share: Double($0.bytes(in: current)) / Double(totalBytes),
                categoryID: $0.rawValue
            )
        }
    }

    private var heroTotal: String {
        guard let selectedCategory else { return StorageUsage.format(totalBytes) }
        return StorageUsage.format(selectedCategory.bytes(in: current))
    }

    private var heroCaption: String {
        selectedCategory?.title ?? String(localized: "In use by Bloom")
    }

    private var allCategoriesSelected: Bool {
        clearSelection.count == LocalCacheCategory.allCases.count
    }

    private var clearBytes: Int64 {
        guard !allCategoriesSelected else { return totalBytes }
        return clearSelection.reduce(0) { $0 + $1.bytes(in: current) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                heroCard

                StorageProgressCard(
                    title: progressTitle,
                    fraction: usageFraction,
                    inUse: StorageUsage.format(totalBytes),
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
        .alert("Clear all cache?", isPresented: $isClearDialogPresented) {
            Button("Clear", role: .destructive) {
                Task { await clear() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Selected data will be removed from this device.")
        }
    }

    private var heroCard: some View {
        StorageHeroCard(
            total: heroTotal,
            caption: heroCaption,
            segments: heroSegments,
            style: .localCache,
            selectedCategoryID: selectedCategory?.rawValue,
            onSelectCategory: selectCategory
        )
    }

    private var categoryCard: some View {
        VStack(spacing: 0) {
            ForEach(LocalCacheCategory.allCases) { category in
                LocalCacheCategoryRow(
                    category: category,
                    bytes: category.bytes(in: current),
                    total: totalBytes,
                    isDimmed: selectedCategory != nil && selectedCategory != category,
                    isChecked: clearSelection.contains(category),
                    onToggle: { toggleClear(category) }
                )
                SettingsCardDivider()
            }
            clearButton
        }
        .background(
            Theme.colors.settingsCard,
            in: RoundedRectangle(cornerRadius: Theme.radius.xl, style: .continuous)
        )
    }

    private var clearSizeText: String {
        StorageUsage.format(clearBytes)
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
                Text(clearSizeText)
                    .font(.system(
                        size: SettingsLayout.storageActionFontSize,
                        weight: .semibold,
                        design: .rounded
                    ))
                    .foregroundStyle(Theme.colors.secondaryText)
                    .contentTransition(.numericText())
                    .animation(.smooth(duration: 0.3), value: clearBytes)
            }
            .frame(maxWidth: .infinity)
            .frame(height: SettingsLayout.storageActionHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(clearBytes == 0 || isClearing)
    }

    private func selectCategory(_ id: Int) {
        guard let category = LocalCacheCategory(rawValue: id) else { return }
        withAnimation(.smooth(duration: SettingsLayout.storageCategoryAnimationDuration)) {
            selectedCategory = selectedCategory == category ? nil : category
        }
    }

    private func toggleClear(_ category: LocalCacheCategory) {
        withAnimation(.smooth(duration: SettingsLayout.storageCategoryAnimationDuration)) {
            if clearSelection.contains(category) {
                clearSelection.remove(category)
            } else {
                clearSelection.insert(category)
            }
        }
    }

    private func clear() async {
        isClearing = true
        let buckets: Set<StorageBucket> = allCategoriesSelected
            ? [.chats, .documents, .media, .cache, .caches, .httpStorages, .splashBoard]
            : Set(clearSelection.map(\.bucket))
        await StorageUsageReader.clear(buckets)
        usage = await StorageUsageReader.read()
        isClearing = false
    }
}

#if DEBUG
    #Preview {
        NavigationStack {
            LocalCacheView()
        }
    }
#endif
