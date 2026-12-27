//
//  ProfileAvatarEditBadge.swift
//  Bloom
//

import SwiftUI

/// Liquid Glass plus badge over the avatar while editing the profile.
struct ProfileAvatarEditBadge: View {
    let model: ProfileAvatarEditBadgeModel

    @AppStorage(AppAccent.storageKey) private var accentRaw = AppAccent.blue.rawValue
    @AppStorage(ClearGlassSetting.storageKey) private var clearGlass = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var accent: AppAccent {
        AppAccent(rawValue: accentRaw) ?? .blue
    }

    var body: some View {
        Image("plus")
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(
                width: Theme.profileHeader.editBadgeIconSize,
                height: Theme.profileHeader.editBadgeIconSize
            )
            .foregroundStyle(accent.contentColor)
            .mask {
                let progress = reduceMotion ? 1 : model.iconOpacity
                let lineWidth = Theme.profileHeader.editBadgeIconSize * 2.5 / 24
                ZStack {
                    ProfilePlusArm(vertical: true)
                        .trim(from: 0, to: progress)
                        .stroke(style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
                    ProfilePlusArm(vertical: false)
                        .trim(from: 0, to: progress)
                        .stroke(style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
                }
            }
            .frame(
                width: Theme.profileHeader.editBadgeSize,
                height: Theme.profileHeader.editBadgeSize
            )
            .glassEffect(
                (clearGlass ? Glass.clear : Glass.regular).interactive().tint(accent.color.opacity(0.5)),
                in: Circle()
            )
            .modifier(ChatStatusPillFlight(
                progress: reduceMotion ? 1 : model.flightProgress,
                scaleProgress: reduceMotion ? 1 : model.scaleProgress,
                rise: reduceMotion ? 0 : model.rise,
                scale: 0.6,
                anchorX: 0.5
            ))
            .blur(radius: reduceMotion ? 0 : model.blur)
            .opacity(reduceMotion ? 1 : model.opacity)
            .accessibilityHidden(true)
    }
}

/// One arm of the plus icon, used as a stroked reveal mask like the chat receipt tick.
private struct ProfilePlusArm: Shape {
    let vertical: Bool

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let inset = rect.width * 0.125
        if vertical {
            path.move(to: CGPoint(x: rect.midX, y: rect.minY + inset))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY - inset))
        } else {
            path.move(to: CGPoint(x: rect.minX + inset, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX - inset, y: rect.midY))
        }
        return path
    }
}
