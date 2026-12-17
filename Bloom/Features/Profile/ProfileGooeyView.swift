//
//  ProfileGooeyView.swift
//  Bloom
//

import SwiftUI

/// The avatar melts into the cutout: the shader draws a black drop, and the full-size avatar is
/// clipped to the shrinking ball, so the face is cropped rather than squashed into the drop.
struct ProfileGooeyView: View {
    let frame: CGSize
    let avatarCenter: CGPoint
    let avatarRadius: CGFloat
    let avatarSize: CGFloat
    let avatarID: String
    let avatarName: String
    let imageBlur: CGFloat
    let islandCenter: CGPoint
    let islandSize: CGSize
    let mergeProgress: CGFloat

    var body: some View {
        if mergeProgress <= 0 {
            // Nothing to melt yet: skip the Metal shader and draw the plain avatar.
            ZStack {
                AvatarView(size: .xxl, id: avatarID, name: avatarName, fills: true)
                    .frame(width: avatarSize, height: avatarSize)
                    .clipShape(Circle())
                    .accessibilityElement(children: .ignore)
                    .accessibilityIdentifier("profileAvatar")
                    .position(avatarCenter)
            }
            .frame(width: frame.width, height: frame.height)
        } else {
            merged
        }
    }

    private var merged: some View {
        ZStack {
            silhouette

            AvatarView(size: .xxl, id: avatarID, name: avatarName, fills: true)
                .frame(width: avatarSize, height: avatarSize)
                .blur(radius: imageBlur)
                .opacity(1 - 0.5 * Double(mergeProgress))
                .accessibilityElement(children: .ignore)
                .accessibilityIdentifier("profileAvatar")
                .mask {
                    Circle()
                        .frame(width: avatarRadius * 2, height: avatarRadius * 2)
                }
                .position(avatarCenter)
                .mask(silhouette)
        }
        .frame(width: frame.width, height: frame.height)
    }

    private var silhouette: some View {
        Rectangle()
            .colorEffect(
                ShaderLibrary.profileGooey(
                    .float2(Float(avatarCenter.x), Float(avatarCenter.y)),
                    .float(Float(avatarRadius)),
                    .float2(Float(islandCenter.x), Float(islandCenter.y)),
                    .float2(Float(islandSize.width / 2), Float(islandSize.height / 2)),
                    .float(Theme.profileHeader.gooeyness * Float(min(1, mergeProgress / 0.2))),
                    .float(0.5)
                )
            )
    }
}
