//
//  ProfileFloatingAvatarView.swift
//  Bloom
//

import SwiftUI
import UIKit

/// Places the gooey avatar above the scroll view and feeds it the current merge geometry.
/// It owns the per-frame observation, so `ProfileView` and the scroll content stay untouched.
struct ProfileFloatingAvatarView: View {
    let scrollState: ProfileScrollState
    let avatar: AvatarSource
    let uploadProgress: Double?
    let previewImage: UIImage?
    let showsEditBadge: Bool
    var allowsPreview: Bool = true

    @State private var blobHost: BlobAvatarHost
    @State private var badgeModel = ProfileAvatarEditBadgeModel()
    @State private var isPreviewing = false
    @State private var isLoadingPreview = false
    @State private var previewOverlay: PhotoPreviewOverlayView?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        scrollState: ProfileScrollState,
        avatar: AvatarSource,
        uploadProgress: Double?,
        previewImage: UIImage?,
        allowsPreview: Bool = true,
        showsEditBadge: Bool = false
    ) {
        self.scrollState = scrollState
        self.avatar = avatar
        self.uploadProgress = uploadProgress
        self.previewImage = previewImage
        self.allowsPreview = allowsPreview
        self.showsEditBadge = showsEditBadge
        _blobHost = State(initialValue: BlobAvatarHost(seed: avatar.blobSeed))
    }

    var body: some View {
        if scrollState.avatarRestMidY != nil, scrollState.mergeProgress < 1 {
            GeometryReader { proxy in
                let globalFrame = proxy.frame(in: .global)
                let originY = globalFrame.minY
                let avatarSize = Theme.profileHeader.avatarSize
                let width = max(avatarSize, scrollState.gooeyIslandSize.width) + 64
                let avatarCenter = CGPoint(x: width / 2, y: scrollState.avatarCenterY - originY)
                let islandCenter = CGPoint(x: width / 2, y: scrollState.islandCenterY - originY)
                let height = max(avatarCenter.y + scrollState.avatarRadius, islandCenter.y) + 64
                let screenCenter = CGPoint(x: proxy.size.width / 2, y: avatarCenter.y)
                let sourceFrame = CGRect(
                    x: globalFrame.midX - avatarSize / 2,
                    y: scrollState.avatarCenterY - avatarSize / 2,
                    width: avatarSize,
                    height: avatarSize
                )

                ZStack {
                    ProfileGooeyView(
                        frame: CGSize(width: width, height: height),
                        avatarCenter: avatarCenter,
                        avatarRadius: scrollState.avatarRadius,
                        avatarSize: avatarSize,
                        avatar: avatar,
                        imageBlur: 12 * scrollState.mergeProgress,
                        islandCenter: islandCenter,
                        islandSize: scrollState.gooeyIslandSize,
                        mergeProgress: scrollState.mergeProgress,
                        overscroll: scrollState.overscroll,
                        localImage: previewImage,
                        blobHost: blobHost,
                        badgeModel: badgeModel
                    )
                    .position(x: proxy.size.width / 2, y: height / 2)
                    .allowsHitTesting(false)

                    if let uploadProgress {
                        Circle()
                            .fill(Color.black.opacity(0.35))
                            .frame(width: avatarSize, height: avatarSize)
                            .position(screenCenter)
                        ProgressView(value: uploadProgress)
                            .progressViewStyle(.circular)
                            .tint(.white)
                            .frame(width: avatarSize * 0.6, height: avatarSize * 0.6)
                            .position(screenCenter)
                    }

                    if allowsPreview {
                        Circle()
                            .fill(Color.clear)
                            .frame(width: avatarSize, height: avatarSize)
                            .contentShape(Circle())
                            .position(screenCenter)
                            .onLongPressGesture(minimumDuration: 0.3) {
                                presentPreview(sourceFrame: sourceFrame)
                            }
                    }
                }
                .allowsHitTesting(allowsPreview)
                .opacity(isPreviewing ? 0 : 1)
                .onDisappear {
                    guard !isPreviewing else { return }
                    previewOverlay?.removeFromSuperview()
                    previewOverlay = nil
                    isLoadingPreview = false
                }
            }
            .ignoresSafeArea()
            .allowsHitTesting(allowsPreview)
            .onChange(of: avatar.blobSeed, initial: true) { _, seed in
                blobHost.update(seed: seed)
            }
            .onChange(of: showsEditBadge, initial: true) { _, shows in
                badgeModel.setVisible(shows, reduceMotion: reduceMotion)
            }
        }
    }

    private func presentPreview(sourceFrame: CGRect) {
        guard !isPreviewing, !isLoadingPreview else { return }
        isLoadingPreview = true
        let avatarSource = avatar
        let optimisticImage = previewImage
        Task {
            let image = await loadAvatarImage(avatar: avatarSource, previewImage: optimisticImage)
            isLoadingPreview = false
            guard let window = keyWindow else { return }
            let media: PhotoPreviewOverlayView.Media
            if let image {
                media = .photo(image)
            } else {
                media = .blob(host: blobHost)
            }
            isPreviewing = true
            showPreview(media: media, sourceFrame: sourceFrame, in: window)
        }
    }

    private func showPreview(
        media: PhotoPreviewOverlayView.Media,
        sourceFrame: CGRect,
        in window: UIWindow
    ) {
        let overlay = PhotoPreviewOverlayView(
            frame: window.bounds,
            media: media,
            sourceFrame: sourceFrame,
            sourceFrameProvider: { sourceFrame },
            sourceCornerRadius: sourceFrame.width / 2
        )
        overlay.onDismiss = {
            isPreviewing = false
            previewOverlay = nil
        }
        window.addSubview(overlay)
        previewOverlay = overlay
        let haptic = UIImpactFeedbackGenerator(style: .heavy)
        haptic.prepare()
        haptic.impactOccurred(intensity: 1)
        overlay.present()
    }

    private var keyWindow: UIWindow? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first { $0.isKeyWindow }
    }

    private func loadAvatarImage(avatar: AvatarSource, previewImage: UIImage?) async -> UIImage? {
        if let previewImage {
            return previewImage
        }
        guard let identifier = avatar.image, !identifier.isEmpty else { return nil }
        if let full = await AvatarImageStore.shared.loadFull(identifier: identifier) {
            return full
        }
        if let cached = AvatarImageStore.shared.cached(
            identifier: identifier,
            targetSize: 512,
            scale: 2
        ) {
            return cached
        }
        return await AvatarImageStore.shared.load(
            identifier: identifier,
            targetSize: 512,
            scale: 2
        )
    }
}
