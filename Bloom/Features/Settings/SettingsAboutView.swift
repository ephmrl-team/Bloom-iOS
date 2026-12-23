//
//  SettingsAboutView.swift
//  Bloom
//

import BloomCore
import SwiftUI

struct SettingsAboutView: View {
    @Environment(Router.self) private var router
    @Environment(BloomManager.self) private var bloomManager
    @Environment(\.openURL) private var openURL
    @State private var logoTapCount = 0
    @State private var logoTapReset: Task<Void, Never>?

    private let contactEmail = "contact@thebloom.pw"

    /// The BloomRoot release bundled with this build.
    private var bloomRootVersion: String {
        "v\(BloomManager.bloomRootVersion)"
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
            VStack(spacing: SettingsLayout.sectionSpacing) {
                card
                linksCard
            }
            .padding(.horizontal, Theme.spacing.lg)
            .padding(.vertical, SettingsLayout.topContentMargin)
        }
        .scrollIndicators(.hidden)
        .background(Theme.colors.settingsBackground)
        .scrollEdgeEffectHidden(true, for: .all)
        .toolbarTitle("About")
        .topVariableBlur(color: Theme.colors.settingsBackground)
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: Theme.spacing.lg) {
            header
            details
        }
        .padding(Theme.spacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Theme.colors.settingsCard,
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
                .contentShape(Rectangle())
                .onTapGesture { handleLogoTap() }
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

    private var linksCard: some View {
        VStack(spacing: 0) {
            Button {
                router.presentModal(.legalDocument(.privacy))
            } label: {
                SettingsRowView(title: "Privacy Policy") {
                    SettingsChevron()
                }
                .aboutRowStyle()
            }
            .buttonStyle(.plain)

            divider

            Button {
                router.presentModal(.legalDocument(.terms))
            } label: {
                SettingsRowView(title: "Terms of Use") {
                    SettingsChevron()
                }
                .aboutRowStyle()
            }
            .buttonStyle(.plain)

            divider

            BloomRootLogExportRow()

            divider

            Button(action: openContact) {
                SettingsRowView(title: "Contact") {
                    HStack(spacing: Theme.spacing.micro) {
                        Text(verbatim: contactEmail)
                            .font(.system(size: SettingsLayout.valueFontSize, weight: .regular, design: .rounded))
                            .foregroundStyle(Theme.colors.secondaryText)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                        SettingsChevron()
                    }
                }
                .aboutRowStyle()
            }
            .buttonStyle(.plain)
        }
        .background(
            Theme.colors.settingsCard,
            in: RoundedRectangle(cornerRadius: Theme.radius.xl, style: .continuous)
        )
    }

    private var divider: some View {
        Rectangle()
            .fill(Theme.colors.border)
            .frame(height: 1)
            .padding(.leading, SettingsLayout.rowHorizontalInset)
    }

    private func openContact() {
        guard let url = URL(string: "mailto:\(contactEmail)") else { return }
        openURL(url)
    }

    private func handleLogoTap() {
        #if DEBUG
            logoTapReset?.cancel()
            logoTapCount += 1
            if logoTapCount >= 10 {
                logoTapCount = 0
                DebugOverlayWindow.shared.toggle(
                    bloomRootMemory: { await bloomManager.bloomRootMemory() }
                )
                return
            }
            logoTapReset = Task { @MainActor in
                try? await Task.sleep(for: .seconds(2))
                guard !Task.isCancelled else { return }
                logoTapCount = 0
            }
        #endif
    }
}

private extension View {
    func aboutRowStyle() -> some View {
        padding(.vertical, SettingsLayout.rowVerticalInset)
            .padding(.horizontal, SettingsLayout.rowHorizontalInset)
    }
}

#if DEBUG
    #Preview {
        NavigationStack {
            SettingsAboutView()
        }
        .environment(Router())
        .environment(BloomManager(backend: MockAPI()))
    }
#endif
