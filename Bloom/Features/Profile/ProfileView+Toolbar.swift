//
//  ProfileView+Toolbar.swift
//  Bloom
//

import SwiftUI

extension ProfileView {
    /// Only your own profile, opened from Settings, offers editing; a peer profile never does.
    @ToolbarContentBuilder
    func profileToolbar(
        isEditing: Bool,
        onEdit: @escaping () -> Void,
        onCancel: @escaping () -> Void,
        onSave: @escaping () -> Void
    ) -> some ToolbarContent {
        if isMe {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if isEditing {
                    ProfileSaveToolbarButton(action: onSave)
                } else {
                    ProfileEditToolbarButton(action: onEdit)
                }
            }
        }
        if isMe, isEditing {
            ToolbarItemGroup(placement: .topBarLeading) {
                ProfileEditCancelButton(action: onCancel)
            }
        }
    }
}
