//
//  ProfileEditModel.swift
//  Bloom
//

import BloomCore
import Foundation
import Observation
import UIKit

@MainActor
@Observable
final class ProfileEditModel {
    let user: User
    var displayName: String
    var bio: String
    var username: String
    var avatar: String?
    var avatarThumbhash: String?
    var isSaving = false
    var alert: ProfileEditAlert?
    var isAvatarPickerPresented = false
    var isUploadingAvatar = false
    var avatarPreviewImage: UIImage?
    var avatarUploadProgress: Double = 0

    static let bioLimit = 100

    init(user: User) {
        self.user = user
        displayName = user.displayName ?? ""
        bio = user.description ?? ""
        username = user.username
        avatar = user.avatar
        avatarThumbhash = user.avatarThumbhash
    }

    var trimmedName: String {
        displayName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var trimmedBio: String {
        bio.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var avatarName: String {
        trimmedName.isEmpty ? username : trimmedName
    }

    var avatarSource: AvatarSource {
        AvatarSource(
            id: user.id,
            name: avatarName,
            seed: user.username,
            image: avatar,
            thumbhash: avatarThumbhash
        )
    }

    func save(using bloomManager: BloomManager) async -> Bool {
        guard !isSaving else { return false }
        if let error = UsernameRules.validate(username) {
            alert = .invalidUsername(error)
            return false
        }
        isSaving = true
        let saved = await bloomManager.updateProfile(
            username: username,
            displayName: trimmedName.isEmpty ? nil : trimmedName,
            description: trimmedBio.isEmpty ? nil : trimmedBio
        )
        isSaving = false
        if !saved {
            alert = .saveFailed
        }
        return saved
    }
}
