//
//  ProfileEditToolbarButton.swift
//  Bloom
//

import SwiftUI

/// The trailing Edit button shared by the profile screen and the Settings header.
struct ProfileEditToolbarButton: View {
    var identifier: String = "profileEditButton"
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text("Edit")
                .font(.system(size: 17, weight: .medium, design: .rounded))
        }
        .tint(Theme.colors.text)
        .accessibilityIdentifier(identifier)
    }
}
