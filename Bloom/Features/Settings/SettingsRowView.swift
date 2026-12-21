//
//  SettingsRowView.swift
//  Bloom
//

import SwiftUI

struct SettingsRowView<Trailing: View>: View {
    let title: LocalizedStringKey
    var icon: String?
    var coloredIcon: SettingsColoredIcon.Kind?
    var tint: SettingsTint = .gray
    var fullColorIcon = false
    var titleColor: Color = Theme.colors.text
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: SettingsLayout.rowIconSpacing) {
            if let coloredIcon {
                SettingsColoredIcon(kind: coloredIcon)
            } else if let icon {
                SettingsIconBadge(icon: icon, tint: tint, fullColorIcon: fullColorIcon)
            }

            Text(title)
                .font(.system(size: SettingsLayout.rowFontSize, weight: .medium, design: .rounded))
                .foregroundStyle(titleColor)
                .lineLimit(2)
                .multilineTextAlignment(.leading)

            Spacer(minLength: Theme.spacing.micro)

            trailing
        }
        .frame(minHeight: SettingsLayout.rowMinHeight)
        .contentShape(Rectangle())
    }
}

struct SettingsRowValue: View {
    private let text: Text

    init(value: String) {
        text = Text(value)
    }

    init(value: LocalizedStringKey) {
        text = Text(value)
    }

    var body: some View {
        HStack(spacing: Theme.spacing.micro) {
            text
                .font(.system(size: SettingsLayout.valueFontSize, weight: .regular, design: .rounded))
                .foregroundStyle(Theme.colors.secondaryText)
                .lineLimit(1)

            SettingsChevron()
        }
    }
}

struct SettingsChevron: View {
    var size: CGFloat = SettingsLayout.chevronSize
    var color: Color = Theme.colors.secondaryText

    var body: some View {
        Image("chevron.right")
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .foregroundStyle(color)
            .accessibilityHidden(true)
    }
}

extension View {
    /// One row shape for every Settings section: insets, separator start and card background.
    func settingsRowStyle() -> some View {
        let separatorLeading = SettingsLayout.separatorLeading

        return listRowInsets(
            EdgeInsets(
                top: SettingsLayout.rowVerticalInset,
                leading: SettingsLayout.rowHorizontalInset,
                bottom: SettingsLayout.rowVerticalInset,
                trailing: SettingsLayout.rowHorizontalInset
            )
        )
        .alignmentGuide(.listRowSeparatorLeading) { _ in separatorLeading }
        .listRowBackground(Theme.colors.settingsCard)
    }
}
