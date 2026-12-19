//
//  ProfileEditView.swift
//  Bloom
//

import BloomCore
import SwiftUI

/// Editing your own name, bio and username. Pushed from the profile screen and built from the same
/// parts: the blurred avatar backdrop, the gooey avatar that merges into the cutout, the same cards.
struct ProfileEditView: View {
    let user: User

    @Environment(BloomManager.self) private var bloomManager
    @Environment(\.dismiss) private var dismiss
    @State private var displayName: String
    @State private var bio: String
    @State private var username: String
    @State private var isSaving = false
    @State private var alert: ProfileEditAlert?
    @State private var scrollState = ProfileScrollState()

    private static let bioLimit = 100

    init(user: User) {
        self.user = user
        _displayName = State(initialValue: user.displayName ?? "")
        _bio = State(initialValue: user.description ?? "")
        _username = State(initialValue: user.username)
    }

    private var trimmedName: String {
        displayName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedBio: String {
        bio.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var hasChanges: Bool {
        trimmedName != (user.displayName ?? "") || trimmedBio != (user.description ?? "")
            || username != user.username
    }

    private var canSave: Bool {
        hasChanges && !isSaving
    }

    private var avatarName: String {
        trimmedName.isEmpty ? username : trimmedName
    }

    var body: some View {
        ZStack {
            ProfileBackgroundView(
                id: user.id,
                name: avatarName,
                seed: user.username,
                scrollState: scrollState
            )
            .ignoresSafeArea()

            form
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .profileToolbarBlur(scrollState: scrollState)
        .overlay {
            ProfileFloatingAvatarView(
                scrollState: scrollState,
                avatarID: user.id,
                avatarName: avatarName,
                avatarSeed: user.username
            )
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                saveButton
            }
        }
        .alert(item: $alert) { alert in
            Alert(
                title: Text(alert.title),
                message: alert.message.map { Text($0) },
                dismissButton: .cancel(Text("OK"))
            )
        }
        .task {
            scrollState.updateStatusBarInset(ProfileScrollState.windowTopInset)
        }
        .onChange(of: bio) { _, value in
            if value.count > Self.bioLimit {
                bio = String(value.prefix(Self.bioLimit))
            }
        }
        .onChange(of: username) { _, value in
            let lowered = value.lowercased()
            if lowered != value {
                username = lowered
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
                    Color.clear
                        .frame(width: Theme.profileHeader.avatarSize, height: Theme.profileHeader.avatarSize)
                        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).midY } action: { midY in
                            scrollState.reportAvatarMidY(midY)
                        }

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
        .contentMargins(.bottom, SettingsLayout.bottomContentMargin, for: .scrollContent)
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, offset in
            scrollState.reportScrollOffset(offset)
        }
    }

    private var saveButton: some View {
        Button {
            Task { await save() }
        } label: {
            Text("Save")
                .font(.system(size: Theme.toolbarTitle.fontSize, weight: .medium, design: .rounded))
                .foregroundStyle(canSave ? Theme.colors.white : Theme.colors.whiteSecondary)
        }
        .buttonStyle(.glassProminent)
        .tint(Theme.colors.primary)
        .disabled(!canSave)
        .accessibilityIdentifier("profileSaveButton")
    }

    private var nameSection: some View {
        section(caption: "Optional. If left blank, your username will be shown instead") {
            ProfileEditField(prompt: "Name", text: $displayName)
        }
    }

    private var bioSection: some View {
        section(caption: "Your bio will be visible to everyone") {
            ProfileEditField(
                prompt: "Just some info about me...",
                text: $bio,
                counter: Self.bioLimit - bio.count,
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
                text: $username,
                prefix: "@",
                isClearable: true,
                isUsername: true
            )
        }
    }

    private func section(caption: LocalizedStringKey, @ViewBuilder field: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: SettingsLayout.captionSpacing) {
            field()
                .profileCard()
            Text(caption)
                .font(.system(size: SettingsLayout.captionFontSize, weight: .medium, design: .rounded))
                .foregroundStyle(Theme.colors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, SettingsLayout.captionInset)
        }
    }

    private func save() async {
        if let error = UsernameRules.validate(username) {
            alert = .invalidUsername(error)
            return
        }
        isSaving = true
        let saved = await bloomManager.updateProfile(
            username: username,
            displayName: trimmedName.isEmpty ? nil : trimmedName,
            description: trimmedBio.isEmpty ? nil : trimmedBio
        )
        isSaving = false

        if saved {
            dismiss()
        } else {
            alert = .saveFailed
        }
    }
}

private enum ProfileEditAlert: Identifiable {
    case invalidUsername(UsernameRules.ValidationError)
    case saveFailed

    var id: String {
        switch self {
        case let .invalidUsername(error): "invalid-\(error.rawValue)"
        case .saveFailed: "saveFailed"
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .invalidUsername: "Invalid username"
        case .saveFailed: "Could not save the profile."
        }
    }

    var message: String? {
        switch self {
        case let .invalidUsername(error): error.message
        case .saveFailed: nil
        }
    }
}
