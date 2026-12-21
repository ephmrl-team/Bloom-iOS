//
//  ProfileScrollState.swift
//  Bloom
//

import SwiftUI
import UIKit

/// The profile's scroll-driven merge geometry. It lives outside the screen's body so a scroll tick
/// only invalidates the views that draw the merge, never `ProfileView.body` or the scroll content.
@Observable
@MainActor
final class ProfileScrollState {
    static let toolbarBlurAnimation: Animation = .easeOut(duration: 0.2)

    private(set) var avatarRestMidY: CGFloat?
    private(set) var nameRestMidY: CGFloat?
    private(set) var headerTextHeight: CGFloat = 0
    private(set) var isToolbarBlurVisible = false
    var scrollOffset: CGFloat = 0
    var statusBarInset: CGFloat = ProfileScrollState.windowTopInset
    @ObservationIgnored private var scrollContentMinY: CGFloat?
    private var scrollContentTopY: CGFloat?

    init() {
        statusBarInset = Self.windowTopInset
        refreshToolbarBlurVisibility()
    }

    /// The window's status bar inset: 47 pt on a notch, 59 pt or more with a Dynamic Island.
    /// The scroll view's own probe reports its content inset, which is larger and not what the cutout needs.
    static var windowTopInset: CGFloat {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        return scene?.windows.first { $0.isKeyWindow }?.safeAreaInsets.top ?? 47
    }

    /// Top inset of the status bar: 59 pt or more means a Dynamic Island, 47 pt means a notch.
    var hasIsland: Bool {
        statusBarInset >= 59
    }

    var islandHeight: CGFloat {
        hasIsland ? Theme.profileHeader.islandHeight : Theme.profileHeader.notchHeight
    }

    var cutoutWidth: CGFloat {
        hasIsland ? Theme.profileHeader.islandWidth : Theme.profileHeader.notchWidth
    }

    /// The cutout's centre, as in the React Native app: 16 pt + a quarter of the inset on island
    /// phones, half the height on notch ones.
    var islandCenterY: CGFloat {
        hasIsland ? 16 + statusBarInset / 4 : islandHeight / 2
    }

    /// The hardware cutout. The shader subtracts it from the drop, so matching it exactly keeps the
    /// drop attached to the island instead of leaving a gap below it.
    var gooeyIslandSize: CGSize {
        CGSize(width: cutoutWidth, height: islandHeight)
    }

    /// How far the avatar flies before it sits inside the cutout.
    var avatarTravel: CGFloat {
        max((avatarRestMidY ?? 0) - islandCenterY, 1)
    }

    var mergeProgress: CGFloat {
        #if DEBUG
            if let forced = ProfileMergeProbe.forcedProgress {
                return forced
            }
        #endif
        return min(max(scrollOffset / avatarTravel, 0), 1)
    }

    private static let nameFlightStart: CGFloat = 1
    private static let nameFlightFraction: CGFloat = 0.3

    /// Scroll distance the name uses to fly to the toolbar once the gooey merge is complete.
    private var nameFlightDistance: CGFloat {
        max(avatarTravel * Self.nameFlightFraction, 1)
    }

    /// The name rides the scroll content until the gooey merge is 100% done, then flies to the toolbar.
    var nameProgress: CGFloat {
        let startOffset = avatarTravel * Self.nameFlightStart
        return min(max((scrollOffset - startOffset) / nameFlightDistance, 0), 1)
    }

    /// Where the name leaves the scrolling header and starts its flight to the toolbar.
    var nameFlightStartY: CGFloat? {
        guard let rest = nameRestMidY else { return nil }
        return rest - avatarTravel * Self.nameFlightStart
    }

    /// The ball shrinks with a smooth ease so it neither races ahead of the scroll nor lags behind.
    var avatarRadius: CGFloat {
        let start = Theme.profileHeader.avatarSize / 2
        let progress = mergeProgress
        let eased = progress * progress * (3 - 2 * progress)
        return start + (islandHeight / 2 - 4 - start) * eased
    }

    /// One to one with the scroll, the same as the React Native app: the ball is pinned to the content.
    /// Negative overscroll keeps moving it with the bounce, positive scroll stops it at the cutout.
    var avatarCenterY: CGFloat {
        let rest = avatarRestMidY ?? islandCenterY
        return rest - min(scrollOffset, avatarTravel)
    }

    /// Pull-down distance at the top of the scroll view, used to grow the resting avatar.
    var overscroll: CGFloat {
        max(-scrollOffset, 0)
    }

    /// Scroll distance used by the snap behavior: the merge, the name's flight and the header text
    /// block. Zero until the header has measured the avatar.
    var snapDistance: CGFloat {
        avatarRestMidY == nil ? 0 : avatarTravel + nameFlightDistance + headerTextHeight
    }

    /// The toolbar title's centre line, where the flying name lands and the avatar's top edge rests.
    var toolbarCenterY: CGFloat {
        statusBarInset + Theme.toolbarTitle.barCenter
    }

    /// Padding that puts the avatar slot's top edge exactly on the toolbar buttons' centre line.
    var avatarTopPadding: CGFloat {
        guard let scrollContentTopY else { return 0 }
        return toolbarCenterY - scrollContentTopY
    }

    func updateStatusBarInset(_ value: CGFloat) {
        guard value > 0 else { return }
        statusBarInset = value
        refreshToolbarBlurVisibility()
    }

    func reportScrollContentTopY(_ value: CGFloat) {
        guard value.isFinite else { return }
        scrollContentMinY = value
        refreshRestContentTop()
    }

    func reportScrollOffset(_ value: CGFloat) {
        guard value.isFinite else { return }
        scrollOffset = value
        refreshRestContentTop()
        refreshToolbarBlurVisibility()
    }

    /// The content probe also reports during the navigation push and while scrolling; only trust
    /// it at rest, where the scroll offset is zero, and keep updating until the transition settles.
    private func refreshRestContentTop() {
        guard abs(scrollOffset) < 1, let scrollContentMinY else { return }
        if scrollContentTopY != scrollContentMinY {
            scrollContentTopY = scrollContentMinY
        }
    }

    /// The slot's global position moves with the scroll; only its rest value is needed. Recording
    /// it at rest avoids writing observable state on every scroll frame.
    func reportAvatarMidY(_ value: CGFloat) {
        guard value > 0, abs(scrollOffset) < 1, avatarRestMidY != value else { return }
        avatarRestMidY = value
        refreshToolbarBlurVisibility()
    }

    func reportNameMidY(_ value: CGFloat) {
        guard value > 0, abs(scrollOffset) < 1, nameRestMidY != value else { return }
        nameRestMidY = value
    }

    func reportHeaderTextHeight(_ value: CGFloat) {
        guard value > 0, value.isFinite, headerTextHeight != value else { return }
        headerTextHeight = value
    }

    private func refreshToolbarBlurVisibility() {
        let visible = mergeProgress >= 1
        if visible != isToolbarBlurVisible {
            isToolbarBlurVisible = visible
        }
    }
}
