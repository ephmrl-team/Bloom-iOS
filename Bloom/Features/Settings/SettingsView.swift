//
//  SettingsView.swift
//  Bloom
//
//  Created by Аскольд on 13.08.2026.
//

import BloomCore
import SwiftUI

struct SettingsView: View {
    @Environment(BloomManager.self) var bloomManager

    @AppStorage(AppearanceMode.storageKey) private var appearanceModeRaw = AppearanceMode.system.rawValue
    @State private var isQRCodePresented = false
    @State private var qrCodeCooldownUntil: Date?
    @State private var editModel: ProfileEditModel?
    @State private var scrollState = ProfileScrollState()
    @State private var initialScrollOffset: CGFloat?
    @Namespace private var qrTransition

    private var isEditingProfile: Bool {
        editModel != nil
    }

    @State var serverMonitor = ServerStatusMonitor(
        historyLimit: SettingsLayout.serverHistoryLimit
    )

    var appearanceMode: AppearanceMode {
        AppearanceMode(rawValue: appearanceModeRaw) ?? .system
    }

    private var profileName: String {
        bloomManager.currentUser?.displayName ?? bloomManager.currentUser?.username ?? ""
    }

    private var profileAvatar: AvatarSource? {
        guard let user = bloomManager.currentUser else { return nil }
        return AvatarSource(
            id: user.id,
            name: profileName,
            seed: user.username,
            image: user.avatar,
            thumbhash: user.avatarThumbhash
        )
    }

    var body: some View {
        ZStack {
            Theme.colors.settingsBackground.ignoresSafeArea()
            settingsSheetContent
        }
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar { settingsToolbar }
        .animation(.default, value: isEditingProfile)
        .navigationDestination(for: SettingsRoute.self) { route in
            destination(for: route)
        }
        .fullScreenCover(isPresented: $isQRCodePresented) {
            if let user = bloomManager.currentUser {
                SettingsQRCodeSheet(username: user.username)
                    .navigationTransition(.zoom(sourceID: QRCodeTransition.id, in: qrTransition))
            }
        }
        .onChange(of: isQRCodePresented) { _, presented in
            if !presented {
                qrCodeCooldownUntil = Date().addingTimeInterval(0.5)
            }
        }
        .task {
            scrollState.updateStatusBarInset(ProfileScrollState.windowTopInset)
            prewarmQRCode()
        }
    }

    private var settingsSheetContent: some View {
        ZStack {
            if let editModel {
                ProfileEditView(model: editModel, scrollState: scrollState)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .transition(.opacity)
            } else {
                content
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .profileToolbarBlur(scrollState: scrollState, color: Theme.colors.settingsBackground)
        .overlay {
            if let avatar = editModel?.avatarSource ?? profileAvatar {
                ProfileFloatingAvatarView(
                    scrollState: scrollState,
                    avatar: avatar,
                    uploadProgress: editModel?.isUploadingAvatar == true ? editModel?.avatarUploadProgress : nil,
                    previewImage: editModel?.avatarPreviewImage,
                    allowsPreview: !isEditingProfile,
                    showsEditBadge: isEditingProfile
                )
            }
        }
        .overlay {
            if !isEditingProfile {
                ProfileFloatingNameView(scrollState: scrollState, name: profileName)
            }
        }
    }

    private var content: some View {
        ScrollView {
            VStack(spacing: 0) {
                Color.clear
                    .frame(height: 0)
                    .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { minY in
                        scrollState.reportScrollContentTopY(minY)
                    }

                VStack(spacing: SettingsLayout.sectionSpacing) {
                    if let user = bloomManager.currentUser {
                        ProfileHeaderView(
                            user: user,
                            chat: nil,
                            isTyping: false,
                            isMe: true,
                            scrollState: scrollState
                        )
                    }

                    profileSection
                    securitySection
                    applicationSection
                    storageSection
                    serverSection
                    aboutSection
                }
                .fontDesign(.rounded)
                .padding(.horizontal, Theme.spacing.lg)
                .padding(.top, scrollState.avatarTopPadding)
                .padding(.bottom, SettingsLayout.bottomContentMargin)
            }
        }
        .scrollIndicators(.hidden)
        .scrollEdgeEffectHidden(true, for: .all)
        .scrollTargetBehavior(ProfileScrollSnapBehavior(mergeDistance: scrollState.snapDistance))
        .onScrollGeometryChange(for: CGFloat.self) { geometry in
            geometry.contentOffset.y + geometry.contentInsets.top
        } action: { _, rawOffset in
            if initialScrollOffset == nil {
                initialScrollOffset = rawOffset
            }
            scrollState.reportScrollOffset(rawOffset - (initialScrollOffset ?? 0))
        }
    }

    @ToolbarContentBuilder
    private var settingsToolbar: some ToolbarContent {
        MorphingToolbarItem(placement: .topBarLeading, value: isEditingProfile) {
            if isEditingProfile {
                ProfileEditCancelButton(identifier: "settingsEditCancelButton") { closeEditing() }
            } else {
                Button {
                    if let until = qrCodeCooldownUntil, Date() < until {
                        return
                    }
                    prewarmQRCode()
                    isQRCodePresented = true
                } label: {
                    Image("qrcode")
                        .renderingMode(.template)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 28, height: 28)
                }
                .tint(Theme.colors.text)
                .accessibilityLabel("QR code")
                .matchedTransitionSource(id: QRCodeTransition.id, in: qrTransition)
            }
        }

        MorphingToolbarItem(placement: .topBarTrailing, value: isEditingProfile) {
            if isEditingProfile {
                ProfileSaveToolbarButton { saveEditing() }
            } else {
                ProfileEditToolbarButton(identifier: "settingsEditButton") { beginEditing() }
            }
        }
    }

    private func prewarmQRCode() {
        guard let user = bloomManager.currentUser else { return }
        QRCodeImageGenerator.prewarm(for: QRCodePayload.make(for: user.username))
    }

    private func beginEditing() {
        guard let user = bloomManager.currentUser else { return }
        scrollState.reportScrollOffset(0)
        editModel = ProfileEditModel(user: user)
    }

    private func closeEditing() {
        editModel = nil
        scrollState.reportScrollOffset(0)
    }

    private func saveEditing() {
        guard let model = editModel else { return }
        Task {
            if await model.save(using: bloomManager) {
                closeEditing()
            }
        }
    }
}

#if DEBUG
    #Preview {
        NavigationStack {
            SettingsView()
        }
        .environment(Router())
        .environment(AppState())
        .environment(BloomManager(backend: MockAPI()))
        .environment(NetworkMonitor())
    }
#endif
