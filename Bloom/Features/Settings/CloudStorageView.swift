//
//  CloudStorageView.swift
//  Bloom
//

import BloomCore
import SwiftUI

/// Cloud storage: the quota summary and the real media file list from BloomCore.
struct CloudStorageView: View {
    @Environment(BloomManager.self) private var bloomManager

    @State private var quota: MediaQuota?

    private var used: Int64 {
        quota?.total.used ?? 0
    }

    private var limit: Int64 {
        quota?.total.limit ?? 0
    }

    private var remaining: Int64 {
        quota?.total.remaining ?? 0
    }

    private var usedFraction: Double {
        guard limit > 0 else { return 0 }
        return min(max(Double(used) / Double(limit), 0), 1)
    }

    private var percent: Int {
        Int((usedFraction * 100).rounded())
    }

    private var progressTitle: String {
        String(format: String(localized: "You used %lld%% of your cloud storage"), percent)
    }

    private var heroSegments: [StorageDotMatrix.Segment] {
        [
            StorageDotMatrix.Segment(color: Theme.colors.primary, share: usedFraction),
            StorageDotMatrix.Segment(color: Theme.colors.primary.opacity(0.18), share: max(1 - usedFraction, 0)),
        ]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                StorageHeroCard(
                    total: StorageUsage.format(used),
                    caption: String(localized: "In use in cloud"),
                    segments: heroSegments
                )

                StorageProgressCard(
                    title: progressTitle,
                    fraction: usedFraction,
                    inUse: StorageUsage.format(used),
                    freeLeft: StorageUsage.format(remaining)
                )
                .padding(.top, SettingsLayout.sectionSpacing)

                Text("Used storage")
                    .font(.system(size: SettingsLayout.rowFontSize, weight: .semibold, design: .rounded))
                    .foregroundStyle(Theme.colors.secondaryText)
                    .padding(.horizontal, SettingsLayout.captionInset)
                    .padding(.top, SettingsLayout.sectionSpacing)

                CloudStorageFilesCard {
                    Task { quota = await bloomManager.mediaQuota() }
                }
                .padding(.top, SettingsLayout.captionSpacing)
            }
            .padding(.horizontal, Theme.spacing.lg)
            .padding(.vertical, SettingsLayout.topContentMargin)
        }
        .scrollIndicators(.hidden)
        .background(Theme.colors.settingsBackground)
        .scrollEdgeEffectHidden(true, for: .all)
        .toolbarTitle("Cloud storage")
        .topVariableBlur(color: Theme.colors.settingsBackground)
        .task { quota = await bloomManager.mediaQuota() }
    }
}

#if DEBUG
    #Preview {
        NavigationStack {
            CloudStorageView()
        }
        .environment(BloomManager(backend: MockAPI()))
    }
#endif
