//
//  ProfileEditView+Avatar.swift
//  Bloom
//

import BloomCore
import SwiftUI
import UIKit

extension ProfileEditView {
    var avatarButton: some View {
        Button {
            model.isAvatarPickerPresented = true
        } label: {
            ZStack {
                Color.clear
                if model.isUploadingAvatar {
                    ProgressView()
                }
            }
            .frame(width: Theme.profileHeader.avatarSize, height: Theme.profileHeader.avatarSize)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(model.isUploadingAvatar)
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).midY } action: { midY in
            scrollState.reportAvatarMidY(midY)
        }
        .accessibilityLabel("Change avatar")
        .accessibilityIdentifier("profileAvatarButton")
    }

    var avatarPicker: some View {
        AttachmentPickerSheet(
            extraActions: [
                AttachmentPickerAction(
                    title: String(localized: "Reset avatar"),
                    systemImage: "arrow.counterclockwise",
                    accessibilityIdentifier: "avatarResetAction"
                ) {
                    resetAvatar()
                },
            ],
            onCameraImage: handleCameraImage,
            onPhotoData: handlePhotoData
        )
    }

    private func handleCameraImage(_ image: UIImage) {
        guard !model.isUploadingAvatar else { return }
        Task {
            await uploadAvatar { AvatarProcessor.process(cameraImage: image) }
        }
    }

    private func handlePhotoData(_ data: Data) {
        guard !model.isUploadingAvatar else { return }
        Task {
            await uploadAvatar { AvatarProcessor.process(data: data) }
        }
    }

    private func resetAvatar() {
        guard !model.isUploadingAvatar else { return }
        Task {
            model.isUploadingAvatar = true
            defer { model.isUploadingAvatar = false }
            guard let updated = await bloomManager.deleteAvatar() else {
                model.alert = .avatarFailed
                return
            }
            model.avatar = updated.avatar
            model.avatarThumbhash = updated.avatarThumbhash
        }
    }

    private func uploadAvatar(process: @Sendable @escaping () -> ProcessedAvatar?) async {
        model.isUploadingAvatar = true
        defer { model.isUploadingAvatar = false }
        let processed = await Task.detached(priority: .userInitiated) {
            process()
        }.value
        guard let processed, let updated = await bloomManager.updateAvatar(
            data: processed.data,
            contentType: "image/webp",
            thumbhash: processed.thumbhash
        ) else {
            model.alert = .avatarFailed
            return
        }
        let identifiers = [updated.avatar, model.avatar].compactMap { $0 }
        await AvatarImageStore.shared.store(data: processed.data, identifiers: identifiers)
        model.avatar = updated.avatar ?? model.avatar
        model.avatarThumbhash = updated.avatarThumbhash ?? processed.thumbhash
    }
}
