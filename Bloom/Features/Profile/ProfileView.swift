//
//  ProfileView.swift
//  Bloom
//

import BloomCore
import SkulletX
import SwiftUI

struct ProfileView: View {
    let userID: String
    let fingerprintDestination: FingerprintDestination

    @Environment(BloomManager.self) private var bloomManager
    @State private var user: User?
    @State private var loadFailed = false
    @State private var exportBytes: Int?
    @State private var isExportPresented = false
    @State private var editModel: ProfileEditModel?
    @State private var scrollState = ProfileScrollState()

    private var isEditingProfile: Bool {
        editModel != nil
    }

    private var chat: ChatResponse? {
        bloomManager.conversations.first { $0.recipient?.id == userID }
    }

    var isMe: Bool {
        userID == bloomManager.currentUser?.id
    }

    /// Shown until `load()` returns: the chat's recipient or the signed-in user, so a profile opened
    /// from a chat paints its content on the first frame instead of a skeleton.
    private var resolvedUser: User? {
        user ?? chat?.recipient ?? (isMe ? bloomManager.currentUser : nil)
    }

    private var avatarName: String {
        resolvedUser?.displayName ?? resolvedUser?.username ?? ""
    }

    private var avatarSeed: String {
        resolvedUser?.username ?? ""
    }

    private var avatarSource: AvatarSource {
        AvatarSource(
            id: userID,
            name: avatarName,
            seed: avatarSeed,
            image: resolvedUser?.avatar,
            thumbhash: resolvedUser?.avatarThumbhash
        )
    }

    var body: some View {
        ZStack {
            Theme.colors.profileBackground
                .ignoresSafeArea()

            if let editModel {
                ProfileEditView(model: editModel, scrollState: scrollState)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .transition(.opacity)
            } else {
                content
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .skulletReveal(isLoading: resolvedUser == nil && !loadFailed) {
                        ProfileSkeleton(isMe: isMe, topPadding: scrollState.avatarTopPadding)
                    }
                    .transition(.opacity)
            }
        }
        .profileToolbarBlur(scrollState: scrollState)
        .overlay {
            ProfileFloatingAvatarView(
                scrollState: scrollState,
                avatar: editModel?.avatarSource ?? avatarSource,
                uploadProgress: editModel?.isUploadingAvatar == true ? editModel?.avatarUploadProgress : nil,
                previewImage: editModel?.avatarPreviewImage,
                allowsPreview: !isEditingProfile,
                showsEditBadge: isEditingProfile
            )
        }
        .overlay {
            if !isEditingProfile {
                ProfileFloatingNameView(scrollState: scrollState, name: avatarName)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            if isMe {
                MorphingToolbarItem(placement: .topBarTrailing, value: isEditingProfile) {
                    if isEditingProfile {
                        ProfileSaveToolbarButton { saveEditing() }
                    } else {
                        ProfileEditToolbarButton { beginEditing() }
                    }
                }
                if isEditingProfile {
                    ToolbarItem(placement: .topBarLeading) {
                        ProfileEditCancelButton { closeEditing() }
                    }
                }
            }
        }
        .animation(.default, value: isEditingProfile)
        .chatExportAlert(isPresented: $isExportPresented, chatID: chat?.id ?? 0)
        .task {
            scrollState.updateStatusBarInset(ProfileScrollState.windowTopInset)
            await load()
            exportBytes = exportEstimate()
        }
        .onChange(of: bloomManager.currentUser) { _, current in
            if isMe, let current {
                user = current
            }
        }
    }

    private func load() async {
        guard var loaded = await bloomManager.user(id: userID) else {
            user = nil
            loadFailed = true
            return
        }
        if !isMe {
            // The user payload carries no block state; the header reads it from this field.
            loaded.isBlocked = await bloomManager.isUserBlocked(id: userID)
        }
        user = loaded
        loadFailed = false
    }

    /// Estimated export size of this chat, computed once instead of on every body evaluation.
    private func exportEstimate() -> Int? {
        guard let store = bloomManager.lastMessagesStore, store.chatID == chat?.id, !store.data.isEmpty else {
            return nil
        }
        return ChatExport.estimatedBytes(store.data)
    }

    private func beginEditing() {
        guard let user = resolvedUser else { return }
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

extension ProfileView {
    @ViewBuilder
    private var content: some View {
        if let user = resolvedUser {
            ScrollView {
                VStack(spacing: 0) {
                    Color.clear
                        .frame(height: 0)
                        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { minY in
                            scrollState.reportScrollContentTopY(minY)
                        }
                    VStack(spacing: Theme.spacing.xxl) {
                        ProfileHeaderView(
                            user: user,
                            chat: chat,
                            isTyping: bloomManager.isTyping(chatID: chat?.id ?? 0),
                            isRecording: bloomManager.isRecording(chatID: chat?.id ?? 0),
                            isMe: isMe,
                            scrollState: scrollState
                        )
                        ProfileDetailsView(user: user)
                        ProfileLinksView(
                            user: user, chat: chat, me: bloomManager.currentUser,
                            exportBytes: exportBytes, destination: fingerprintDestination,
                            onExport: isMe ? nil : chat.map { _ in
                                { isExportPresented = true }
                            }
                        )
                        if isMe {
                            ProfileAccountActionsView()
                        }
                    }
                    .fontDesign(.rounded)
                    .padding(.horizontal, Theme.spacing.lg)
                    .padding(.top, scrollState.avatarTopPadding)
                    .padding(.bottom, Theme.spacing.xxxl)
                }
            }
            .scrollIndicators(.hidden)
            .scrollEdgeEffectHidden(true, for: .all)
            .scrollTargetBehavior(ProfileScrollSnapBehavior(mergeDistance: scrollState.snapDistance))
            .onScrollGeometryChange(for: CGFloat.self) { geometry in
                geometry.contentOffset.y + geometry.contentInsets.top
            } action: { _, offset in
                scrollState.reportScrollOffset(offset)
            }
        } else if loadFailed {
            ContentUnavailableView {
                Label("Couldn't load profile", image: "cloud")
            } description: {
                Text("Check your connection and try again.")
            } actions: {
                Button("Try again") {
                    Task { await load() }
                }
            }
        } else {
            Color.clear
        }
    }
}
