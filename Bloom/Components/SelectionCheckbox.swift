//
//  SelectionCheckbox.swift
//  Bloom
//

import SwiftUI

/// The circular checkmark shared by local cache categories and multi-select rows.
struct SelectionCheckbox: View {
    let isChecked: Bool
    let tint: Color

    var body: some View {
        ZStack {
            Circle()
                .fill(tint)
                .modifier(RadialRevealMask(progress: isChecked ? 1 : 0))
            Circle()
                .strokeBorder(
                    Theme.colors.border,
                    lineWidth: SettingsLayout.storageCategoryBorderWidth
                )
            checkmark
        }
        .frame(
            width: SettingsLayout.storageCategoryBadgeSize,
            height: SettingsLayout.storageCategoryBadgeSize
        )
        .frame(width: SettingsLayout.badgeSize, height: SettingsLayout.badgeSize)
        .animation(.smooth(duration: SettingsLayout.storageCategoryAnimationDuration), value: isChecked)
        .accessibilityHidden(true)
    }

    private var checkmark: some View {
        Image("checkmark")
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(
                width: SettingsLayout.storageCategoryCheckSize,
                height: SettingsLayout.storageCategoryCheckSize
            )
            .foregroundStyle(Theme.colors.white)
            .mask(
                ChatStatusCheckShape()
                    .trim(from: 0, to: isChecked ? 1 : 0)
                    .stroke(
                        style: StrokeStyle(
                            lineWidth: SettingsLayout.storageCategoryCheckStroke,
                            lineCap: .round,
                            lineJoin: .round
                        )
                    )
            )
            .opacity(isChecked ? 1 : 0)
    }
}

private struct RadialRevealMask: ViewModifier, Animatable {
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        let radius = SettingsLayout.storageCategoryBadgeSize / 2
        let feather: CGFloat = 2
        let start = radius - progress * (radius + feather)
        content.mask(
            RadialGradient(
                stops: [
                    .init(color: .clear, location: 0),
                    .init(color: .white, location: 1),
                ],
                center: .center,
                startRadius: start,
                endRadius: start + feather
            )
        )
    }
}
