//
//  ProfileEditCancelButton.swift
//  Bloom
//

import SwiftUI

/// The leading cancel icon shared by the profile screen and the Settings header while editing.
struct ProfileEditCancelButton: View {
    var identifier: String = "profileEditCancelButton"
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image("x.mark")
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: 28, height: 28)
        }
        .tint(Theme.colors.text)
        .accessibilityLabel("Cancel")
        .accessibilityIdentifier(identifier)
    }
}
