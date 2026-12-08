//
//  ProfileBackgroundView.swift
//  Bloom
//

import BlurSwiftUI
import BlurUIKit
import SwiftUI

/// The same avatar the header shows, stretched over the whole screen and blurred, so the backdrop
/// belongs to the person instead of being a plain tint. The fade at the bottom keeps content readable.
struct ProfileBackgroundView: View {
    let id: String
    let name: String

    var body: some View {
        Theme.colors.profileBackground
            .overlay {
                AvatarView(size: .xxl, square: true, id: id, name: name, fills: true)
                    .blur(radius: 40)
            }
            .overlay { blur(direction: .down, radius: 10) }
            .overlay { blur(direction: .up, radius: 20) }
            .overlay {
                LinearGradient(
                    colors: [
                        Theme.colors.profileBackground.opacity(0.7),
                        Theme.colors.profileBackground,
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .clipped()
            .accessibilityHidden(true)
    }

    private func blur(direction: VariableBlur.Direction, radius: CGFloat) -> some View {
        VariableBlur(direction: direction)
            .maximumBlurRadius(radius)
            .dimmingAlpha(nil)
            .passesTouchesThrough(true)
    }
}
