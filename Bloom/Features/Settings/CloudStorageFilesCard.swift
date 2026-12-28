//
//  CloudStorageFilesCard.swift
//  Bloom
//

import BloomCore
import SwiftUI
import UIKit

/// The cloud file list card with loading, error, empty, pagination and preview states.
struct CloudStorageFilesCard: View {
    @Environment(BloomManager.self) private var bloomManager
    @Environment(CloudStorageModel.self) private var model

    @State private var previewOverlay: PhotoPreviewOverlayView?
    @State private var previewingFileID: Int64?
    @State private var isLoadingPreview = false

    var body: some View {
        content
            .background(
                Theme.colors.settingsCard,
                in: RoundedRectangle(cornerRadius: Theme.radius.xl, style: .continuous)
            )
            .task { await model.reload(using: bloomManager) }
            .onDisappear {
                previewOverlay?.removeFromSuperview()
                previewOverlay = nil
                previewingFileID = nil
            }
    }

    @ViewBuilder
    private var content: some View {
        if model.isLoading {
            ProgressView()
                .frame(maxWidth: .infinity)
                .frame(height: SettingsLayout.keyRowHeight)
        } else if model.loadFailed {
            errorState
        } else if model.files.isEmpty {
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
                .font(.system(
                    size: SettingsLayout.storageCategoryFontSize,
                    weight: .semibold,
                    design: .rounded
                ))
                .foregroundStyle(Theme.colors.text)
            Text("Check your connection and try again.")
                .font(.system(
                    size: SettingsLayout.captionFontSize,
                    weight: .medium,
                    design: .rounded
                ))
                .foregroundStyle(Theme.colors.secondaryText)
            Button("Try again") {
                Task { await model.reload(using: bloomManager) }
            }
            .font(.system(
                size: SettingsLayout.storageActionFontSize,
                weight: .semibold,
                design: .rounded
            ))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Theme.spacing.xl)
    }

    private var fileList: some View {
        VStack(spacing: 0) {
            ForEach(model.files, id: \.id) { file in
                CloudStorageFileRow(
                    file: file,
                    isEditing: model.isEditing,
                    isSelected: model.selectedIDs.contains(file.id),
                    isPreviewHidden: previewingFileID == file.id,
                    onSelect: { model.toggleSelection(file) },
                    onPreview: { frame in presentPreview(file: file, sourceFrame: frame) }
                )
                .overlay(alignment: .bottom) {
                    if file.id != model.files.last?.id {
                        SettingsCardDivider(hasIcon: true)
                            .padding(
                                .leading,
                                model.isEditing
                                    ? SettingsLayout.badgeSize + SettingsLayout.rowIconSpacing
                                    : 0
                            )
                            .allowsHitTesting(false)
                    }
                }
            }

            if model.hasMore {
                loadMoreButton
            }
        }
    }

    private var loadMoreButton: some View {
        Button {
            Task { await model.loadMore(using: bloomManager) }
        } label: {
            Group {
                if model.isLoadingMore {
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
        .disabled(model.isLoadingMore)
    }

    private func presentPreview(file: MediaFile, sourceFrame: CGRect) {
        guard previewOverlay == nil, !isLoadingPreview,
              let attachment = file.attachment, attachment.kind == "image",
              let window = keyWindow
        else { return }
        isLoadingPreview = true
        Task {
            let image = await loadPreviewImage(attachment: attachment)
            isLoadingPreview = false
            guard let image, previewOverlay == nil else { return }
            showPreview(image: image, fileID: file.id, sourceFrame: sourceFrame, in: window)
        }
    }

    private func showPreview(image: UIImage, fileID: Int64, sourceFrame: CGRect, in window: UIWindow) {
        let source = sourceFrame.isEmpty
            ? CGRect(x: window.bounds.midX, y: window.bounds.midY, width: 1, height: 1)
            : sourceFrame
        let overlay = PhotoPreviewOverlayView(
            frame: window.bounds,
            media: .photo(image),
            sourceFrame: source,
            sourceFrameProvider: { source },
            sourceCornerRadius: SettingsLayout.badgeRadius
        )
        overlay.onDismiss = {
            previewOverlay = nil
            previewingFileID = nil
        }
        previewingFileID = fileID
        window.addSubview(overlay)
        previewOverlay = overlay
        let haptic = UIImpactFeedbackGenerator(style: .heavy)
        haptic.prepare()
        haptic.impactOccurred(intensity: 1)
        overlay.present()
    }

    private func loadPreviewImage(attachment: MediaAttachment) async -> UIImage? {
        if let cached = ChatLinkPreviewImageLoader.cached(attachment.id) {
            return cached
        }
        if let loaded = await ChatLinkPreviewImageLoader.image(for: attachment, loader: { attachment in
            await ChatLinkPreviewImageLoader.load(attachment: attachment, manager: bloomManager)
        }) {
            return loaded
        }
        guard let thumbhash = attachment.thumbhash, !thumbhash.isEmpty else { return nil }
        if let cached = AvatarImageStore.shared.cachedPlaceholder(for: thumbhash) {
            return cached
        }
        return await AvatarImageStore.shared.placeholder(for: thumbhash)
    }

    private var keyWindow: UIWindow? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first { $0.isKeyWindow }
    }
}
