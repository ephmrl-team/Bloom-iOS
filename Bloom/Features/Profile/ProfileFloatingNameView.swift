//
//  ProfileFloatingNameView.swift
//  Bloom
//

import SwiftUI

/// The name shrinks from 26 pt semibold to the 17 pt semibold toolbar title. The header copy rides
/// the scroll until the gooey merge is complete; this overlay takes over and flies to the toolbar
/// over the next few points of scroll. The size is a `scaleEffect` of `17/26`, and it reads the
/// merge progress itself so the screen's body stays idle.
struct ProfileFloatingNameView: View {
    let scrollState: ProfileScrollState
    let name: String

    var body: some View {
        if let startY = scrollState.nameFlightStartY, scrollState.nameProgress > 0 {
            GeometryReader { proxy in
                let originY = proxy.frame(in: .global).minY
                let progress = scrollState.nameProgress
                let start = startY - originY
                let end = scrollState.toolbarCenterY - originY
                let nameY = start + (end - start) * progress
                let scale = 1 + (Theme.toolbarTitle.fontSize / Theme.profileHeader.nameFontSize - 1) * progress

                Text(name)
                    .font(.system(
                        size: Theme.profileHeader.nameFontSize,
                        weight: Theme.profileHeader.nameFontWeight,
                        design: .rounded
                    ))
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: proxy.size.width - 2 * (Theme.spacing.lg + Theme.spacing.sm))
                    .scaleEffect(scale)
                    .position(x: proxy.size.width / 2, y: nameY)
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}
