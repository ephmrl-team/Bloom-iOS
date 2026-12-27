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
    let avatar: AvatarSource
    let imageBlur: CGFloat
    let islandCenter: CGPoint
    let islandSize: CGSize
    let mergeProgress: CGFloat
    let overscroll: CGFloat
    let localImage: UIImage?
    let blobHost: BlobAvatarHost?
    let badgeModel: ProfileAvatarEditBadgeModel

    var body: some View {
        if mergeProgress <= 0 {
            // Nothing to melt yet: skip the Metal shader and draw the plain avatar.
            let pull = min(max(overscroll, 0) / Theme.profileHeader.overscrollDistance, 1)
            let scale = 1 + pull * Theme.profileHeader.overscrollScale
            ZStack {
                ZStack(alignment: .bottomTrailing) {
                    AvatarView(
                        size: .xxl,
                        image: avatar.image,
                        thumbhash: avatar.thumbhash,
                        id: avatar.id,
                        name: avatar.name,
                        seed: avatar.seed,
                        animated: true,
                        fills: true,
                        localImage: localImage,
                        blobHost: blobHost
                    )
                    .frame(width: avatarSize, height: avatarSize)
                    .clipShape(Circle())
                    if badgeModel.isPresented {
                        ProfileAvatarEditBadge(model: badgeModel)
                            .padding(Theme.spacing.xxs)
                    }
                }
                .frame(width: avatarSize, height: avatarSize)
                .scaleEffect(scale, anchor: .bottom)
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
            Theme.colors.black

            ZStack {
                EquatableView(
                    content: ProfileGooeyAvatar(
                        avatar: avatar,
                        size: avatarSize,
                        localImage: localImage,
                        blobHost: blobHost
                    )
                )
                .position(avatarCenter)

                if badgeModel.isPresented {
                    ProfileAvatarEditBadge(model: badgeModel)
                        .scaleEffect(badgeScale)
                        .position(badgeCenter)
                }
            }
            .frame(width: frame.width, height: frame.height)
            .compositingGroup()
            .blur(radius: imageBlur)
            .opacity(1 - 0.5 * Double(easedProgress))
            .accessibilityElement(children: .ignore)
            .accessibilityIdentifier("profileAvatar")

            neckFade
        }
        .frame(width: frame.width, height: frame.height)
        .mask(silhouette)
    }

    private var badgeScale: CGFloat {
        let avatarScale = avatarRadius / (avatarSize / 2)
        let retract = max(1 - easedProgress * 1.25, 0)
        return max(avatarScale * retract, 0.01)
    }

    private var badgeCenter: CGPoint {
        let offset = (
            avatarSize / 2
                - Theme.profileHeader.editBadgeSize / 2
                - Theme.spacing.xxs
        ) * badgeScale
        return CGPoint(x: avatarCenter.x + offset, y: avatarCenter.y + offset)
    }

    private var badgeRadius: CGFloat {
        guard badgeModel.isPresented else { return 0 }
        return Theme.profileHeader.editBadgeSize / 2 * badgeScale * CGFloat(badgeModel.opacity)
    }

    private var easedProgress: CGFloat {
        let progress = mergeProgress
        return progress * progress * (3 - 2 * progress)
    }

    /// The bridge stays black at the cutout and dissolves into the blurred avatar over the neck.
    private var neckFade: some View {
        let islandBottom = islandCenter.y + islandSize.height / 2
        let fadeHeight = max(islandSize.height * 0.55, 1)
        return LinearGradient(
            stops: [
                .init(color: Theme.colors.black, location: 0),
                .init(color: Theme.colors.black.opacity(0.88), location: 0.22),
                .init(color: Theme.colors.black.opacity(0.55), location: 0.5),
                .init(color: Theme.colors.black.opacity(0.18), location: 0.78),
                .init(color: .clear, location: 1),
            ],
            startPoint: UnitPoint(x: 0.5, y: islandBottom / max(frame.height, 1)),
            endPoint: UnitPoint(x: 0.5, y: (islandBottom + fadeHeight) / max(frame.height, 1))
        )
    }

    private var gooeyness: Float {
        let endFade = min(max((1 - mergeProgress) / Theme.profileHeader.gooeyEndFade, 0), 1)
        return Theme.profileHeader.gooeyness * Float(min(1, mergeProgress / 0.2) * endFade)
    }

    private var silhouette: some View {
        Rectangle()
            .colorEffect(
                ShaderLibrary.profileGooey(
                    .float2(Float(avatarCenter.x), Float(avatarCenter.y)),
                    .float(Float(avatarRadius)),
                    .float2(Float(islandCenter.x), Float(islandCenter.y)),
                    .float2(Float(islandSize.width / 2), Float(islandSize.height / 2)),
                    .float2(Float(badgeCenter.x), Float(badgeCenter.y)),
                    .float(Float(badgeRadius)),
                    .float(gooeyness),
                    .float(0.5)
                )
            )
    }
}

/// Keeps the avatar content from rebuilding on every scroll tick; only the mask and blur change.
private struct ProfileGooeyAvatar: View, Equatable {
    let avatar: AvatarSource
    let size: CGFloat
    let localImage: UIImage?
    let blobHost: BlobAvatarHost?

    static func == (lhs: ProfileGooeyAvatar, rhs: ProfileGooeyAvatar) -> Bool {
        lhs.avatar == rhs.avatar && lhs.size == rhs.size && lhs.localImage === rhs.localImage
            && lhs.blobHost === rhs.blobHost
    }

    var body: some View {
        AvatarView(
            size: .xxl,
            image: avatar.image,
            thumbhash: avatar.thumbhash,
            id: avatar.id,
            name: avatar.name,
            seed: avatar.seed,
            animated: true,
            fills: true,
            localImage: localImage,
            blobHost: blobHost
        )
        .frame(width: size, height: size)
    }
}
