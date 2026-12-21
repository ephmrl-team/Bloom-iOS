//
//  ProfileEditView+Avatar.swift
//  Bloom
//

import BloomCore
import SwiftUI
import UIKit

extension ProfileEditView {
    var avatarSource: AvatarSource {
        AvatarSource(
            id: user.id,
            name: avatarName,
            seed: user.username,
            image: avatar,
            thumbhash: avatarThumbhash
        )
    }

    var avatarButton: some View {
        Button {
            isAvatarPickerPresented = true
        } label: {
            ZStack {
                Color.clear
                if isUploadingAvatar {
                    ProgressView()
                }
            }
            .frame(width: Theme.profileHeader.avatarSize, height: Theme.profileHeader.avatarSize)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(isUploadingAvatar)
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
        guard !isUploadingAvatar else { return }
        Task {
            await uploadAvatar { AvatarProcessor.process(cameraImage: image) }
        }
    }

    private func handlePhotoData(_ data: Data) {
        guard !isUploadingAvatar else { return }
        Task {
            await uploadAvatar { AvatarProcessor.process(data: data) }
        }
    }

    private func resetAvatar() {
        guard !isUploadingAvatar else { return }
        Task {
            isUploadingAvatar = true
            defer { isUploadingAvatar = false }
            guard let updated = await bloomManager.deleteAvatar() else {
                alert = .avatarFailed
                return
            }
            avatar = updated.avatar
            avatarThumbhash = updated.avatarThumbhash
        }
    }

    private func uploadAvatar(process: @Sendable @escaping () -> ProcessedAvatar?) async {
        isUploadingAvatar = true
        defer { isUploadingAvatar = false }
        let processed = await Task.detached(priority: .userInitiated) {
            process()
        }.value
        guard let processed, let updated = await bloomManager.updateAvatar(
            data: processed.data,
            contentType: "image/webp",
            thumbhash: processed.thumbhash
        ) else {
            alert = .avatarFailed
            return
        }
        let identifiers = [updated.avatar, avatar].compactMap { $0 }
        await AvatarImageStore.shared.store(data: processed.data, identifiers: identifiers)
        avatar = updated.avatar ?? avatar
        avatarThumbhash = updated.avatarThumbhash ?? processed.thumbhash
    }
}
