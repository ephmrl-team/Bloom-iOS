//
//  CloudStorageFilesCard.swift
//  Bloom
//

import BloomCore
import SwiftUI

/// The cloud file list card with loading, error, empty, pagination and per-file deletion states.
struct CloudStorageFilesCard: View {
    let onDeleted: () -> Void

    @Environment(BloomManager.self) private var bloomManager

    @State private var files: [MediaFile] = []
    @State private var hasMore = false
    @State private var nextCursor: Int64?
    @State private var isLoading = true
    @State private var isLoadingMore = false
    @State private var loadFailed = false
    @State private var filePendingDeletion: MediaFile?
    @State private var showDeleteError = false

    var body: some View {
        content
            .background(
                Theme.colors.settingsCard,
                in: RoundedRectangle(cornerRadius: Theme.radius.xl, style: .continuous)
            )
            .task { await reload() }
            .confirmationDialog(
                "Delete file?",
                isPresented: Binding(
                    get: { filePendingDeletion != nil },
                    set: {
                        if !$0 {
                            filePendingDeletion = nil
                        }
                    }
                ),
                titleVisibility: .visible
            ) {
                Button("Delete", role: .destructive) {
                    Task { await deletePendingFile() }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("The file will be removed from cloud storage. Chat attachments that use it may stop working.")
            }
            .alert("Action failed. Try again.", isPresented: $showDeleteError) {
                Button("OK", role: .cancel) {}
            }
    }

    @ViewBuilder
    private var content: some View {
        if isLoading {
            ProgressView()
                .frame(maxWidth: .infinity)
                .frame(height: SettingsLayout.keyRowHeight)
        } else if loadFailed {
            errorState
        } else if files.isEmpty {
            Text("No files in cloud storage yet.")
                .font(.system(size: SettingsLayout.valueFontSize, weight: .regular, design: .rounded))
                .foregroundStyle(Theme.colors.secondaryText)
                .frame(maxWidth: .infinity)
                .frame(height: SettingsLayout.keyRowHeight)
        } else {
            fileList
        }
    }

    private var errorState: some View {
        VStack(spacing: Theme.spacing.md) {
            Text("Couldn't load cloud storage")
                .font(.system(size: SettingsLayout.storageCategoryFontSize, weight: .semibold, design: .rounded))
                .foregroundStyle(Theme.colors.text)
            Text("Check your connection and try again.")
                .font(.system(size: SettingsLayout.captionFontSize, weight: .medium, design: .rounded))
                .foregroundStyle(Theme.colors.secondaryText)
            Button("Try again") {
                Task { await reload() }
            }
            .font(.system(size: SettingsLayout.storageActionFontSize, weight: .semibold, design: .rounded))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Theme.spacing.xl)
    }

    private var fileList: some View {
        VStack(spacing: 0) {
            ForEach(files, id: \.id) { file in
                CloudStorageFileRow(file: file) {
                    filePendingDeletion = file
                }
                cardDivider
            }

            if hasMore {
                loadMoreButton
            }
        }
    }

    private var cardDivider: some View {
        Rectangle()
            .fill(Theme.colors.border)
            .frame(height: 1)
            .padding(.horizontal, SettingsLayout.rowHorizontalInset)
    }

    private var loadMoreButton: some View {
        Button {
            Task { await loadMore() }
        } label: {
            Group {
                if isLoadingMore {
                    ProgressView()
                } else {
                    Text("Load more")
                        .font(.system(
                            size: SettingsLayout.storageActionFontSize,
                            weight: .semibold,
                            design: .rounded
                        ))
                        .foregroundStyle(Theme.colors.primary)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: SettingsLayout.storageActionHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isLoadingMore)
    }

    private func reload() async {
        isLoading = true
        loadFailed = false
        if let list = await bloomManager.mediaFiles(limit: 50, beforeID: 0) {
            files = list.items
            hasMore = list.hasMore
            nextCursor = list.nextCursor
        } else {
            files = []
            hasMore = false
            nextCursor = nil
            loadFailed = true
        }
        isLoading = false
    }

    private func loadMore() async {
        guard !isLoadingMore, hasMore else { return }
        isLoadingMore = true
        let cursor = nextCursor ?? files.last?.id ?? 0
        if let list = await bloomManager.mediaFiles(limit: 50, beforeID: cursor) {
            files.append(contentsOf: list.items)
            hasMore = list.hasMore
            nextCursor = list.nextCursor
        }
        isLoadingMore = false
    }

    private func deletePendingFile() async {
        guard let file = filePendingDeletion else { return }
        filePendingDeletion = nil
        if await bloomManager.deleteMediaFile(uploadID: file.id) {
            files.removeAll { $0.id == file.id }
            onDeleted()
        } else {
            showDeleteError = true
        }
    }
}
