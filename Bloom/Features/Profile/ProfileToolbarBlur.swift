//
//  ProfileToolbarBlur.swift
//  Bloom
//

import SwiftUI

/// The profile's own top blur: the shared header blur layer, tinted with the profile backdrop color.
/// It reads the merge progress itself, so the screen's body never invalidates while scrolling.
struct ProfileToolbarBlur: View {
    let scrollState: ProfileScrollState

    private var isVisible: Bool {
        scrollState.mergeProgress >= 1
    }

    var body: some View {
        TopVariableBlurLayer(color: Theme.colors.profileBackground)
            .allowsHitTesting(false)
            .opacity(isVisible ? 1 : 0)
            .animation(.easeOut(duration: 0.2), value: isVisible)
    }
}

extension View {
    /// Fades the profile-only top blur in once the avatar has fully merged into the cutout.
    func profileToolbarBlur(scrollState: ProfileScrollState) -> some View {
        overlay(alignment: .top) {
            ProfileToolbarBlur(scrollState: scrollState)
        }
    }
}
