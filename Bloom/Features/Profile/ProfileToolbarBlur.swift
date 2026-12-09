//
//  ProfileToolbarBlur.swift
//  Bloom
//

import SwiftUI

/// The profile's own top blur: no dimming tint, but the same radius and overlap as the shared
/// header blur so the merged avatar and name sit on a softer edge than a standard header.
struct ProfileToolbarBlur: View {
    var body: some View {
        GeometryReader { geometry in
            VariableBlurView(
                height: geometry.safeAreaInsets.top + VariableBlurView.overlap,
                color: nil,
                dimming: false
            )
        }
        .allowsHitTesting(false)
    }
}

extension View {
    /// Fades the profile-only top blur in once the avatar has fully merged into the cutout.
    func profileToolbarBlur(isVisible: Bool) -> some View {
        overlay(alignment: .top) {
            ProfileToolbarBlur()
                .opacity(isVisible ? 1 : 0)
                .animation(.easeOut(duration: 0.2), value: isVisible)
        }
    }
}
