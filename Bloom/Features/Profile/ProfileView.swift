//
//  ProfileView.swift
//  Bloom
//

import SkulletX
import SwiftUI
import UIKit

struct ProfileView: View {
    let userID: String
    let fingerprintDestination: FingerprintDestination

    @Environment(BloomManager.self) private var bloomManager
    @Environment(Router.self) private var router
    @State private var user: User?
    @State private var loadFailed = false
    @State private var scrollValue: CGFloat?
    @State private var scrollBaseline: CGFloat?
    @State private var restMidY: CGFloat?
    @State private var nameRestMidY: CGFloat?
    @State private var isEditingProfile = false

    private var chat: ChatResponse? {
        bloomManager.conversations.first { $0.recipient?.id == userID }
    }

    var isMe: Bool {
        userID == bloomManager.currentUser?.id
    }

    private var avatarName: String {
        user?.displayName ?? user?.username ?? ""
    }

    /// Estimated export size of this chat, computed from the messages already in memory.
    private var exportBytes: Int? {
        guard let store = bloomManager.lastMessagesStore, store.chatID == chat?.id, !store.data.isEmpty else {
            return nil
        }
        return ChatExport.estimatedBytes(store.data)
    }

    /// Top inset of the status bar: 59 pt or more means a Dynamic Island, 47 pt means a notch.
    private var statusBarInset: CGFloat {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)?
            .safeAreaInsets.top ?? 47
    }

    private var hasIsland: Bool {
        statusBarInset >= 59
    }

    private var islandHeight: CGFloat {
        hasIsland ? Theme.profileHeader.islandHeight : Theme.profileHeader.notchHeight
    }

    private var cutoutWidth: CGFloat {
        hasIsland ? Theme.profileHeader.islandWidth : Theme.profileHeader.notchWidth
    }

    /// The cutout's centre, as in the React Native app: 16 pt + a quarter of the inset on island
    /// phones, half the height on notch ones.
    private var islandCenterY: CGFloat {
        hasIsland ? islandHeight / 2 + statusBarInset / 4 : islandHeight / 2
    }

    /// The gooey cutout is a little narrower and taller than the hardware island so the melt reads cleanly.
    private var gooeyIslandSize: CGSize {
        guard hasIsland else {
            return CGSize(width: cutoutWidth, height: islandHeight + 9)
        }
        return CGSize(width: cutoutWidth - 10, height: islandHeight + 7.5)
    }

    /// The avatar slot's centre while the screen is at the top. It is captured once at rest: the slot
    /// does not change its own layout while scrolling, so a per-frame measurement would freeze the
    /// avatar in place while the content moves under it.
    private var avatarRestMidY: CGFloat {
        restMidY ?? 0
    }

    private var scrollOffset: CGFloat {
        guard let scrollValue else { return 0 }
        return scrollValue - (scrollBaseline ?? scrollValue)
    }

    /// How far the avatar flies before it sits inside the cutout.
    private var avatarTravel: CGFloat {
        max(avatarRestMidY - islandCenterY, 1)
    }

    private var mergeProgress: CGFloat {
        #if DEBUG
            if let forced = Self.forcedMergeProgress {
                return forced
            }
        #endif
        return min(max(scrollOffset / avatarTravel, 0), 1)
    }

    #if DEBUG
        /// DEBUG probe: `-ProfileMerge 0.5` pretends the screen is scrolled half way, so a screenshot
        /// can show the merge without a real scroll gesture.
        private static var forcedMergeProgress: CGFloat? {
            let arguments = ProcessInfo.processInfo.arguments
            guard let index = arguments.firstIndex(of: "-ProfileMerge"),
                  arguments.indices.contains(index + 1),
                  let value = Double(arguments[index + 1])
            else {
                return nil
            }
            return CGFloat(min(max(value, 0), 1))
        }
    #endif

    /// The ball shrinks faster than it travels and ends below the cutout's height.
    private var avatarRadius: CGFloat {
        let start = Theme.profileHeader.avatarSize / 2
        let end = islandHeight / 2 - 4
        return start + (end - start) * pow(mergeProgress, 0.75)
    }

    /// One to one with the scroll, the same as the React Native app: the ball is pinned to the content.
    private var avatarCenterY: CGFloat {
        max(avatarRestMidY - avatarTravel * mergeProgress, islandCenterY)
    }

    var body: some View {
        ZStack {
            ProfileBackgroundView(id: userID, name: avatarName)
                .ignoresSafeArea()

            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .skulletReveal(isLoading: user == nil && !loadFailed) { ProfileSkeleton(isMe: isMe) }
        }
        .profileToolbarBlur(isVisible: mergeProgress >= 1)
        .overlay {
            if restMidY != nil, mergeProgress < 1 {
                ProfileFloatingAvatarView(
                    avatarCenterY: avatarCenterY,
                    avatarRadius: avatarRadius,
                    avatarSize: Theme.profileHeader.avatarSize,
                    avatarID: userID,
                    avatarName: avatarName,
                    imageBlur: 12 * mergeProgress,
                    islandCenterY: islandCenterY,
                    islandSize: gooeyIslandSize,
                    mergeProgress: mergeProgress
                )
            }
        }
        .overlay {
            if let nameRestMidY, mergeProgress > 0 {
                ProfileFloatingNameView(
                    name: avatarName,
                    startY: nameRestMidY,
                    toolbarCenterY: statusBarInset + Theme.toolbarTitle.barCenter,
                    mergeProgress: mergeProgress
                )
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            profileToolbar(isEditing: $isEditingProfile)
        }
        .task { await load() }
        .onChange(of: bloomManager.currentUser) { _, current in
            if isMe, let current { user = current }
        }
    }

    @ViewBuilder
    private var content: some View {
        if let user {
            ScrollView {
                VStack(spacing: Theme.spacing.xxl) {
                    ProfileHeaderView(
                        user: user,
                        chat: chat,
                        isTyping: bloomManager.isTyping(chatID: chat?.id ?? 0),
                        isMe: isMe,
                        nameOpacity: mergeProgress > 0 ? 0 : 1,
                        subtitleOpacity: Double(1 - mergeProgress),
                        onAvatarMidY: { value in
                            guard restMidY == nil, value > 0 else { return }
                            restMidY = value
                            if let scrollValue {
                                scrollBaseline = scrollValue
                            }
                        },
                        onNameMidY: { value in
                            guard nameRestMidY == nil, value > 0 else { return }
                            nameRestMidY = value
                        }
                    )
                    ProfileDetailsView(user: user)
                    ProfileLinksView(
                        user: user, chat: chat, me: bloomManager.currentUser,
                        exportBytes: exportBytes, destination: fingerprintDestination,
                        onExport: isMe ? nil : chat.map { chat in
                            { router.presentModal(.chatExport(chatID: chat.id)) }
                        }
                    )
                    if isMe {
                        ProfileAccountActionsView()
                    }
                }
                .fontDesign(.rounded)
                .padding(.horizontal, Theme.spacing.lg)
                .padding(.top, -Theme.profileHeader.avatarOverlap)
                .padding(.bottom, Theme.spacing.xxxl)
            }
            .scrollIndicators(.hidden)
            .navigationDestination(isPresented: $isEditingProfile) {
                ProfileEditView(user: user)
            }
            .onScrollGeometryChange(for: CGFloat.self) { geometry in
                geometry.contentOffset.y + geometry.contentInsets.top
            } action: { _, value in
                scrollValue = value
                if scrollBaseline == nil, restMidY != nil {
                    scrollBaseline = value
                }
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

    private func load() async {
        user = await bloomManager.user(id: userID)
        loadFailed = user == nil
    }
}
