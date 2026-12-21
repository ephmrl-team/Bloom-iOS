//
//  ServerStatusLeftBlur.swift
//  Bloom
//

import BlurSwiftUI
import BlurUIKit
import SwiftUI

/// The left-edge blur on the server status card, reusing the top blur's strength and dimming.
struct ServerStatusLeftBlur: View {
    let color: Color

    var body: some View {
        VariableBlur(direction: .left)
            .maximumBlurRadius(VariableBlurView.maximumBlurRadius)
            .dimmingClearExtension(VariableBlurView.dimmingClearExtension)
            .dimmingAlpha(VariableBlurView.dimmingAlpha)
            .passesTouchesThrough(true)
            .dimmingTintColor(color)
    }
}
