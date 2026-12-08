//
//  ProfileFloatingAvatarView.swift
//  Bloom
//

import SwiftUI

/// Places the gooey avatar above the scroll view and feeds it the current merge geometry.
struct ProfileFloatingAvatarView: View {
    let avatarCenterY: CGFloat
    let avatarRadius: CGFloat
    let avatarSize: CGFloat
    let avatarID: String
    let avatarName: String
    let imageBlur: CGFloat
    let islandCenterY: CGFloat
    let islandSize: CGSize
    let mergeProgress: CGFloat

    var body: some View {
        GeometryReader { proxy in
            let originY = proxy.frame(in: .global).minY
            let width = max(avatarSize, islandSize.width) + 64
            let avatarCenter = CGPoint(x: width / 2, y: avatarCenterY - originY)
            let islandCenter = CGPoint(x: width / 2, y: islandCenterY - originY)
            let height = max(avatarCenter.y + avatarRadius, islandCenter.y) + 64

            ProfileGooeyView(
                frame: CGSize(width: width, height: height),
                avatarCenter: avatarCenter,
                avatarRadius: avatarRadius,
                avatarSize: avatarSize,
                avatarID: avatarID,
                avatarName: avatarName,
                imageBlur: imageBlur,
                islandCenter: islandCenter,
                islandSize: islandSize,
                mergeProgress: mergeProgress
            )
            .position(x: proxy.size.width / 2, y: height / 2)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}
