//
//  ProfileToolbarBlur.swift
//  Bloom
//

import SwiftUI

/// The profile's own top blur: the shared header blur layer, tinted with the profile backdrop color.
/// It reads the merge progress itself, so the screen's body never invalidates while scrolling.
struct ProfileToolbarBlur: View {
    let scrollState: ProfileScrollState
    var color: Color = Theme.colors.profileBackground

    private var isVisible: Bool {
        scrollState.isToolbarBlurVisible
    }

    var body: some View {
        TopVariableBlurLayer(color: color)
            .allowsHitTesting(false)
            .opacity(isVisible ? 1 : 0)
            .animation(ProfileScrollState.toolbarBlurAnimation, value: isVisible)
    }
}

extension View {
    /// Fades the profile-only top blur in once the avatar has fully merged into the cutout.
    func profileToolbarBlur(
        scrollState: ProfileScrollState,
        color: Color = Theme.colors.profileBackground
    ) -> some View {
        overlay(alignment: .top) {
            ProfileToolbarBlur(scrollState: scrollState, color: color)
        }
    }
}
