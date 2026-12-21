//
//  SettingsCard.swift
//  Bloom
//

import SwiftUI

/// The white rounded section card shared by Settings screens built with a ScrollView.
struct SettingsCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            content
        }
        .background(
            Theme.colors.settingsCard,
            in: RoundedRectangle(cornerRadius: Theme.radius.xl, style: .continuous)
        )
    }
}

/// A separator inside `SettingsCard`, starting at the row text inset.
struct SettingsCardDivider: View {
    var leading: CGFloat = SettingsLayout.rowHorizontalInset + SettingsLayout.separatorLeading

    var body: some View {
        Rectangle()
            .fill(Theme.colors.border)
            .frame(height: 1)
            .padding(.leading, leading)
            .padding(.trailing, SettingsLayout.rowHorizontalInset)
    }
}

extension View {
    /// Row insets for a row placed inside `SettingsCard` instead of a List.
    func settingsCardRow() -> some View {
        padding(.vertical, SettingsLayout.rowVerticalInset)
            .padding(.horizontal, SettingsLayout.rowHorizontalInset)
    }
}
