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
    @State private var model = CloudStorageModel()
    @State private var isDeleteDialogPresented = false
    @State private var showDeleteError = false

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

    private var deleteDialogTitle: LocalizedStringKey {
        model.selectedIDs.count > 1 ? "Delete files?" : "Delete file?"
    }

    private var deleteDialogMessage: LocalizedStringKey {
        model.selectedIDs.count > 1
            ? "The files will be removed from cloud storage. Chat attachments that use them may stop working."
            : "The file will be removed from cloud storage. Chat attachments that use it may stop working."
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

                CloudStorageFilesCard()
                    .padding(.top, SettingsLayout.captionSpacing)
            }
            .padding(.horizontal, Theme.spacing.lg)
            .padding(.vertical, SettingsLayout.topContentMargin)
        }
        .environment(model)
        .scrollIndicators(.hidden)
        .background(Theme.colors.settingsBackground)
        .scrollEdgeEffectHidden(true, for: .all)
        .toolbarTitle("Cloud storage")
        .toolbar { cloudStorageToolbar }
        .animation(.default, value: model.isEditing)
        .animation(.default, value: model.hasSelection)
        .topVariableBlur(color: Theme.colors.settingsBackground)
        .task { quota = await bloomManager.mediaQuota() }
        .alert(deleteDialogTitle, isPresented: $isDeleteDialogPresented) {
            Button("Delete", role: .destructive) {
                Task { await deleteSelected() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(deleteDialogMessage)
        }
        .alert("Action failed. Try again.", isPresented: $showDeleteError) {
            Button("OK", role: .cancel) {}
        }
    }

    @ToolbarContentBuilder
    private var cloudStorageToolbar: some ToolbarContent {
        if model.isEditing && model.hasSelection {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    isDeleteDialogPresented = true
                } label: {
                    Image("trash")
                        .renderingMode(.template)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 28, height: 28)
                }
                .tint(Theme.colors.red)
                .accessibilityLabel("Delete selected")
                .disabled(model.isDeleting)
            }
        }

        MorphingToolbarItem(placement: .topBarTrailing, value: model.isEditing) {
            if model.isEditing {
                ProfileEditToolbarButton(title: "Done", identifier: "cloudStorageEditButton") {
                    model.endEditing()
                }
            } else {
                ProfileEditToolbarButton(identifier: "cloudStorageEditButton") {
                    model.beginEditing()
                }
            }
        }
    }

    private func deleteSelected() async {
        let countBefore = model.files.count
        let allSucceeded = await model.deleteSelected(using: bloomManager)
        if model.files.count != countBefore {
            quota = await bloomManager.mediaQuota()
        }
        if !allSucceeded {
            showDeleteError = true
        }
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
