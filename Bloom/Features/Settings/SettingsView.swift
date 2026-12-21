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
    @State private var isEditingProfile = false
    @State private var scrollState = ProfileScrollState()
    @State private var initialScrollOffset: CGFloat?
    @State var serverMonitor = ServerStatusMonitor(
        apiVersion: BloomManager.bloomRootVersion,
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
            content
        }
        .profileToolbarBlur(scrollState: scrollState, color: Theme.colors.settingsBackground)
        .overlay {
            if let profileAvatar {
                ProfileFloatingAvatarView(scrollState: scrollState, avatar: profileAvatar)
            }
        }
        .overlay {
            ProfileFloatingNameView(scrollState: scrollState, name: profileName)
        }
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar { settingsToolbar }
        .navigationDestination(for: SettingsRoute.self) { route in
            destination(for: route)
        }
        .navigationDestination(isPresented: $isEditingProfile) {
            editProfileDestination
        }
        .sheet(isPresented: $isQRCodePresented) {
            if let user = bloomManager.currentUser {
                SettingsQRCodeSheet(username: user.username)
            }
        }
        .task {
            scrollState.updateStatusBarInset(ProfileScrollState.windowTopInset)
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
        ToolbarItem(placement: .topBarLeading) {
            Button {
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
        }

        ToolbarItem(placement: .topBarTrailing) {
            ProfileEditToolbarButton(identifier: "settingsEditButton") {
                isEditingProfile = true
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
