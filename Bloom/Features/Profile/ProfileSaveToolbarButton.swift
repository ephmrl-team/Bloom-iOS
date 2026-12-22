//
//  ProfileSaveToolbarButton.swift
//  Bloom
//

import SwiftUI

/// Trailing Save button shown while editing your profile in place.
struct ProfileSaveToolbarButton: View {
    @AppStorage(AppAccent.storageKey) private var accentRaw = AppAccent.blue.rawValue
    let action: () -> Void

    private var accent: AppAccent {
        AppAccent(rawValue: accentRaw) ?? .blue
    }

    var body: some View {
        Button(action: action) {
            Text("Save")
                .font(.system(size: Theme.toolbarTitle.fontSize, weight: .medium, design: .rounded))
                .foregroundStyle(accent.contentColor)
        }
        .buttonStyle(.glassProminent)
        .tint(accent.color)
        .accessibilityIdentifier("profileSaveButton")
    }
}
