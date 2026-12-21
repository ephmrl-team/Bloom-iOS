//
//  SettingsRowLink.swift
//  Bloom
//

import SwiftUI

/// A Settings row that pushes its route.
struct SettingsRowLink<Content: View>: View {
    let route: SettingsRoute
    @ViewBuilder var content: Content

    var body: some View {
        NavigationLink(value: route) {
            content
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
