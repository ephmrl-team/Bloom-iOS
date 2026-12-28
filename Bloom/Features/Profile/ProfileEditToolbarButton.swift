//
//  ProfileEditToolbarButton.swift
//  Bloom
//

import SwiftUI

/// The plain-text trailing toolbar button shared by profile edit, Settings and sheets.
struct ProfileEditToolbarButton: View {
    var title: LocalizedStringKey = "Edit"
    var identifier: String = "profileEditButton"
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 17, weight: .medium, design: .rounded))
        }
        .tint(Theme.colors.text)
        .accessibilityIdentifier(identifier)
    }
}
