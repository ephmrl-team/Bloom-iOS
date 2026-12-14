//
//  ProfileView+Toolbar.swift
//  Bloom
//

import SwiftUI

extension ProfileView {
    /// Only your own profile, opened from Settings, offers editing; a peer profile never does.
    @ToolbarContentBuilder
    var profileToolbar: some ToolbarContent {
        if isMe {
            ToolbarItem(placement: .topBarTrailing) {
                Button {} label: {
                    Text("Edit")
                        .font(.system(size: 17, weight: .medium, design: .rounded))
                }
                .tint(Theme.colors.text)
                .accessibilityIdentifier("profileEditButton")
            }
        }
    }
}
