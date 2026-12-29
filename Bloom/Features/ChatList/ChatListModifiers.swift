//
//  ChatListModifiers.swift
//  Bloom
//
//  Created by Аскольд on 12.08.2026.
//

import BlurSwiftUI
import BlurUIKit
import SwiftUI

struct VariableBlurView: View {
    /// Final radius after the profile's 1.5x boost, written out to keep the call site simple.
    static let maximumBlurRadius: CGFloat = 4.875
    /// The blur reaches 12 pt past the safe area so its edge is not visible under the toolbar.
    static let overlap: CGFloat = 12
    static let dimmingClearExtension: VariableBlur.GradientSizing = .relative(fraction: 0.3)
    static let dimmingAlpha: VariableBlur.DimmingAlpha = .interfaceStyle(
        lightModeAlpha: 0.9,
        darkModeAlpha: 0.9
    )

    let height: CGFloat
    let color: Color?
    var dimming = true
    var dimmingAlpha: VariableBlur.DimmingAlpha = Self.dimmingAlpha

    var body: some View {
        VariableBlur(direction: .down)
            .maximumBlurRadius(Self.maximumBlurRadius)
            .dimmingClearExtension(Self.dimmingClearExtension)
            .dimmingAlpha(dimming ? dimmingAlpha : nil)
            .passesTouchesThrough(true)
            .dimmingTintColor(color)
            .frame(height: height)
            .ignoresSafeArea(edges: .top)
    }
}

struct TopVariableBlurLayer: View {
    let color: Color
    /// Height of extra tint painted behind the blur, for the gap a top bounce opens.
    var fill: CGFloat = 0
    /// Extra chrome floating under the toolbar that the blur must cover.
    var extraHeight: CGFloat = 0
    var dimmingAlpha: VariableBlur.DimmingAlpha = VariableBlurView.dimmingAlpha

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .top) {
                if fill > 0 {
                    color
                        .frame(height: fill)
                        .ignoresSafeArea(edges: .top)
                }
                VariableBlurView(
                    height: geometry.safeAreaInsets.top + VariableBlurView.overlap + extraHeight,
                    color: color,
                    dimmingAlpha: dimmingAlpha
                )
            }
        }
    }
}

struct TopVariableBlurModifier: ViewModifier, Animatable {
    var color: Color = Theme.colors.background
    /// Height of extra tint painted behind the blur, for the gap a top bounce opens.
    var fill: CGFloat = 0
    /// Extra chrome floating under the toolbar that the blur must cover.
    var extraHeight: CGFloat = 0
    /// Mixes the pinned block colour into the tint, so the header follows the list.
    var tintProgress: CGFloat?
    var dimmingAlpha: VariableBlur.DimmingAlpha = VariableBlurView.dimmingAlpha

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(tintProgress ?? 0, extraHeight) }
        set {
            if tintProgress != nil {
                tintProgress = newValue.first
            }
            extraHeight = newValue.second
        }
    }

    private var resolvedColor: Color {
        guard let tintProgress else {
            return color
        }
        return color.mix(with: Theme.colors.secondaryBackground, by: tintProgress)
    }

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                TopVariableBlurLayer(
                    color: resolvedColor,
                    fill: fill,
                    extraHeight: extraHeight,
                    dimmingAlpha: dimmingAlpha
                )
            }
    }
}

struct BottomSafeAreaGradientModifier: ViewModifier {
    let height: CGFloat?

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                GeometryReader { geometry in
                    ZStack(alignment: .bottom) {
                        LinearGradient(
                            colors: [
                                Theme.colors.background.opacity(0.8),
                                Theme.colors.background.opacity(0.45),
                                Theme.colors.background.opacity(0),
                            ],
                            startPoint: .bottom,
                            endPoint: .top
                        )
                        .frame(height: (height != nil) ? height : geometry.safeAreaInsets.bottom)
                    }
                    .frame(
                        width: geometry.size.width,
                        height: height ?? geometry.size.height,
                        alignment: .bottom
                    )
                    .ignoresSafeArea(edges: .bottom)
                    .allowsHitTesting(false)
                    .offset(y: (height != nil) ? 0 : geometry.safeAreaInsets.bottom)
                }
            }
    }
}

extension View {
    func topVariableBlur(
        color: Color = Theme.colors.background,
        fill: CGFloat = 0,
        extraHeight: CGFloat = 0,
        dimmingAlpha: VariableBlur.DimmingAlpha = VariableBlurView.dimmingAlpha
    ) -> some View {
        modifier(TopVariableBlurModifier(
            color: color,
            fill: fill,
            extraHeight: extraHeight,
            dimmingAlpha: dimmingAlpha
        ))
    }

    func topVariableBlur(fill: CGFloat, tintProgress: CGFloat) -> some View {
        modifier(TopVariableBlurModifier(fill: fill, tintProgress: tintProgress))
    }

    func bottomSafeAreaGradient(height: CGFloat? = nil) -> some View {
        modifier(BottomSafeAreaGradientModifier(height: height))
    }
}
