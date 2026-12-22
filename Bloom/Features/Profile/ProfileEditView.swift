//
//  ProfileEditView.swift
//  Bloom
//

import BloomCore
import SwiftUI

/// Editing your own name, bio and username. Shown in place of the profile content so the avatar
/// stays put while the rest crossfades.
struct ProfileEditView: View {
    @Bindable var model: ProfileEditModel
    let scrollState: ProfileScrollState

    @Environment(BloomManager.self) var bloomManager

    var body: some View {
        form
            .sheet(isPresented: $model.isAvatarPickerPresented) {
                avatarPicker
            }
            .alert(item: $model.alert) { alert in
                Alert(
                    title: Text(alert.title),
                    message: alert.message.map { Text($0) },
                    dismissButton: .cancel(Text("OK"))
                )
            }
            .onChange(of: model.bio) { _, value in
                if value.count > ProfileEditModel.bioLimit {
                    model.bio = String(value.prefix(ProfileEditModel.bioLimit))
                }
            }
            .onChange(of: model.username) { _, value in
                let lowered = value.lowercased()
                if lowered != value {
                    model.username = lowered
                }
            }
    }

    private var form: some View {
        ScrollView {
            VStack(spacing: 0) {
                Color.clear
                    .frame(height: 0)
                    .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { minY in
                        scrollState.reportScrollContentTopY(minY)
                    }
                VStack(spacing: Theme.spacing.xxl) {
                    avatarButton

                    nameSection
                    bioSection
                    usernameSection
                }
                .fontDesign(.rounded)
                .padding(.horizontal, Theme.spacing.lg)
                .padding(.top, scrollState.avatarTopPadding)
                .padding(.bottom, Theme.spacing.xxxl)
            }
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .scrollEdgeEffectHidden(true, for: .all)
        .scrollTargetBehavior(ProfileScrollSnapBehavior(mergeDistance: scrollState.snapDistance))
        .contentMargins(.bottom, SettingsLayout.bottomContentMargin, for: .scrollContent)
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, offset in
            scrollState.reportScrollOffset(offset)
        }
    }

    private var nameSection: some View {
        section(caption: "Optional. If left blank, your username will be shown instead") {
            ProfileEditField(prompt: "Name", text: $model.displayName)
        }
    }

    private var bioSection: some View {
        section(caption: "Your bio will be visible to everyone") {
            ProfileEditField(
                prompt: "Just some info about me...",
                text: $model.bio,
                counter: ProfileEditModel.bioLimit - model.bio.count,
                isMultiline: true
            )
        }
    }

    private var usernameSection: some View {
        section(
            caption: "Username: 3–30 chars, starts with a letter, ends with a letter or digit, a-z, 0-9, - and _, no --"
        ) {
            ProfileEditField(
                prompt: "Username",
                text: $model.username,
                prefix: "@",
                isClearable: true,
                isUsername: true
            )
        }
    }

    private func section(caption: LocalizedStringKey, @ViewBuilder field: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: SettingsLayout.captionSpacing) {
            SettingsCard {
                field()
            }
            Text(caption)
                .font(.system(size: SettingsLayout.captionFontSize, weight: .medium, design: .rounded))
                .foregroundStyle(Theme.colors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, SettingsLayout.captionInset)
        }
    }
}
