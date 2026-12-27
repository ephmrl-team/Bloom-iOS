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
            .contentShape(Rectangle())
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
                    kind: .avatar(seed: model.avatarSource.blobSeed),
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
        model.avatarPreviewImage = image
        Task {
            await uploadAvatar { AvatarProcessor.process(cameraImage: image) }
        }
    }

    private func handlePhotoData(_ data: Data) {
        guard !model.isUploadingAvatar else { return }
        model.avatarPreviewImage = UIImage(data: data)
        Task {
            await uploadAvatar { AvatarProcessor.process(data: data) }
        }
    }

    private func resetAvatar() {
        guard !model.isUploadingAvatar else { return }
        Task {
            model.isUploadingAvatar = true
            model.avatarPreviewImage = nil
            model.avatarUploadProgress = 0.5
            defer {
                model.isUploadingAvatar = false
                model.avatarUploadProgress = 0
            }
            guard let updated = await bloomManager.deleteAvatar() else {
                model.alert = .avatarFailed
                return
            }
            model.avatar = updated.avatar
            model.avatarThumbhash = updated.avatarThumbhash
            model.avatarUploadProgress = 1
        }
    }

    private func uploadAvatar(process: @Sendable @escaping () -> ProcessedAvatar?) async {
        model.isUploadingAvatar = true
        model.avatarUploadProgress = 0.08
        let ticker = startProgressTicker()
        defer { finishAvatarUpload(ticker: ticker) }
        let processed = await Task.detached(priority: .userInitiated) {
            process()
        }.value
        guard let processed else {
            model.alert = .avatarFailed
            return
        }
        model.avatarUploadProgress = 0.35
        guard let updated = await bloomManager.updateAvatar(
            data: processed.data,
            contentType: "image/webp",
            thumbhash: processed.thumbhash
        ) else {
            model.alert = .avatarFailed
            return
        }
        ticker.cancel()
        model.avatarUploadProgress = 0.92
        await finishAvatarUpdate(processed: processed, updated: updated)
    }

    private func finishAvatarUpdate(processed: ProcessedAvatar, updated: User) async {
        let identifiers = [updated.avatar, model.avatar].compactMap { $0 }
        await AvatarImageStore.shared.store(data: processed.data, identifiers: identifiers)
        model.avatar = updated.avatar ?? model.avatar
        model.avatarThumbhash = updated.avatarThumbhash ?? processed.thumbhash
        model.avatarUploadProgress = 1
    }

    private func finishAvatarUpload(ticker: Task<Void, Never>) {
        ticker.cancel()
        model.isUploadingAvatar = false
        model.avatarUploadProgress = 0
        model.avatarPreviewImage = nil
    }

    private func startProgressTicker() -> Task<Void, Never> {
        let model = model
        return Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(140))
                guard !Task.isCancelled, model.isUploadingAvatar, model.avatarUploadProgress < 0.85 else {
                    return
                }
                model.avatarUploadProgress = min(0.85, model.avatarUploadProgress + 0.05)
            }
        }
    }
}
