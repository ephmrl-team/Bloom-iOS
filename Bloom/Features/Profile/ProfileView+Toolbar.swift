//
//  ProfileView+Toolbar.swift
//  Bloom
//

import SwiftUI

extension ProfileView {
    /// Only your own profile, opened from Settings, offers editing; a peer profile never does.
    @ToolbarContentBuilder
    func profileToolbar(isEditing: Binding<Bool>) -> some ToolbarContent {
        if isMe {
            ToolbarItem(placement: .topBarTrailing) {
                ProfileEditToolbarButton {
                    isEditing.wrappedValue = true
                }
            }
        }
    }
}
