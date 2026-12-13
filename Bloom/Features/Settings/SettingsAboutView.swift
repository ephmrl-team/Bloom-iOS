//
//  SettingsAboutView.swift
//  Bloom
//

import SwiftUI

struct SettingsAboutView: View {
    /// The BloomRoot release bundled with this build.
    private var bloomRootVersion: String {
        "v\(BloomRootClient.version)"
    }

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
    }

    private var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"
    }

    private var bundleID: String {
        Bundle.main.bundleIdentifier ?? "—"
    }

    var body: some View {
        ScrollView {
            card
                .padding(.horizontal, Theme.spacing.lg)
                .padding(.vertical, Theme.spacing.xxl)
        }
        .scrollIndicators(.hidden)
        .background(Theme.colors.background)
        .scrollEdgeEffectHidden(true, for: .all)
        .contentMargins(.bottom, SettingsLayout.bottomContentMargin, for: .scrollContent)
        .toolbarTitle("About")
        .topVariableBlur()
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: Theme.spacing.lg) {
            header
            details
        }
        .padding(Theme.spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Theme.colors.foreground,
            in: RoundedRectangle(cornerRadius: Theme.radius.xl, style: .continuous)
        )
    }

    private var header: some View {
        HStack(spacing: Theme.spacing.lg) {
            Image("GiantLogo")
                .resizable()
                .scaledToFit()
                .frame(width: SettingsLayout.aboutLogoSize, height: SettingsLayout.aboutLogoSize)
                .clipShape(RoundedRectangle(cornerRadius: SettingsLayout.aboutLogoRadius, style: .continuous))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: Theme.spacing.micro) {
                Text("Bloom for iOS")
                    .font(.system(size: SettingsLayout.aboutTitleFontSize, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.colors.text)

                Text("Version \(version) (\(build))")
                    .font(.system(size: SettingsLayout.valueFontSize, weight: .medium, design: .rounded))
                    .foregroundStyle(Theme.colors.secondaryText)
            }
        }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: Theme.spacing.micro) {
            Text("Bloom root: \(bloomRootVersion)")
                .font(.system(size: SettingsLayout.valueFontSize, weight: .medium, design: .rounded))
                .foregroundStyle(Theme.colors.secondaryText)

            Text("Package name: \(bundleID)")
                .font(.system(size: SettingsLayout.valueFontSize, weight: .medium, design: .rounded))
                .foregroundStyle(Theme.colors.secondaryText)
        }
    }
}

#Preview {
    NavigationStack {
        SettingsAboutView()
    }
}
