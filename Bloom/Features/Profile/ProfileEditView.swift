//
//  ProfileEditView.swift
//  Bloom
//

import BloomCore
import SwiftUI

/// Editing your own name, bio and username. Pushed from the profile screen and built from the same
/// parts: the solid backdrop, the gooey avatar that merges into the cutout, the same cards.
struct ProfileEditView: View {
    let user: User

    @Environment(BloomManager.self) var bloomManager
    @Environment(\.dismiss) private var dismiss
    @AppStorage(AppAccent.storageKey) private var accentRaw = AppAccent.blue.rawValue
    @State var displayName: String
    @State var bio: String
    @State var username: String
    @State var isSaving = false
    @State var alert: ProfileEditAlert?
    @State var scrollState = ProfileScrollState()
    @State var avatar: String?
    @State var avatarThumbhash: String?
    @State var isAvatarPickerPresented = false
    @State var isUploadingAvatar = false

    private static let bioLimit = 100

    init(user: User) {
        self.user = user
        _displayName = State(initialValue: user.displayName ?? "")
        _bio = State(initialValue: user.description ?? "")
        _username = State(initialValue: user.username)
        _avatar = State(initialValue: user.avatar)
        _avatarThumbhash = State(initialValue: user.avatarThumbhash)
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
        hasChanges && !isSaving && !isUploadingAvatar
    }

    var avatarName: String {
        trimmedName.isEmpty ? username : trimmedName
    }

    var body: some View {
        ZStack {
            Theme.colors.profileBackground
                .ignoresSafeArea()

            form
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .profileToolbarBlur(scrollState: scrollState)
        .overlay {
            ProfileFloatingAvatarView(scrollState: scrollState, avatar: avatarSource)
        }
        .sheet(isPresented: $isAvatarPickerPresented) {
            avatarPicker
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
