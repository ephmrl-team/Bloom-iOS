//
//  ProfileFloatingNameView.swift
//  Bloom
//

import SwiftUI

/// The name shrinks from 26 pt bold to the 17 pt semibold toolbar title on the gooey clock.
/// The size is a `scaleEffect` of `17/26`; the weight switches at 0.85 because `Font.Weight`
/// is not interpolatable.
struct ProfileFloatingNameView: View {
    let name: String
    let startY: CGFloat
    let toolbarCenterY: CGFloat
    let mergeProgress: CGFloat

    var body: some View {
        GeometryReader { proxy in
            let originY = proxy.frame(in: .global).minY
            let start = startY - originY
            let end = toolbarCenterY - originY
            let nameY = start + (end - start) * mergeProgress
            let scale = 1 + (Theme.toolbarTitle.fontSize / Theme.profileHeader.nameFontSize - 1) * mergeProgress
            let weight: Font.Weight = mergeProgress >= 0.85 ? Theme.toolbarTitle.fontWeight : .bold

            Text(name)
                .font(.system(size: Theme.profileHeader.nameFontSize, weight: weight, design: .rounded))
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
