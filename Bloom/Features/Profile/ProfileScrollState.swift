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
    var avatarMidY: CGFloat?
    var nameMidY: CGFloat?
    var scrollOffset: CGFloat = 0
    var statusBarInset: CGFloat = 47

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
        hasIsland ? islandHeight / 2 + statusBarInset / 4 : islandHeight / 2
    }

    /// The hardware cutout. The shader subtracts it from the drop, so matching it exactly keeps the
    /// drop attached to the island instead of leaving a gap below it.
    var gooeyIslandSize: CGSize {
        CGSize(width: cutoutWidth, height: islandHeight)
    }

    /// The avatar slot's centre at rest. The slot moves with the scroll content, so its current
    /// position plus the offset is the same value at every scroll position and cannot be captured
    /// too early during the zoom transition.
    var avatarRestMidY: CGFloat {
        (avatarMidY ?? 0) + scrollOffset
    }

    /// How far the avatar flies before it sits inside the cutout.
    var avatarTravel: CGFloat {
        max(avatarRestMidY - islandCenterY, 1)
    }

    var mergeProgress: CGFloat {
        #if DEBUG
            if let forced = ProfileMergeProbe.forcedProgress {
                return forced
            }
        #endif
        return min(max(scrollOffset / avatarTravel, 0), 1)
    }

    /// The name's centre at rest, derived the same way as the avatar's.
    var nameRestMidY: CGFloat? {
        nameMidY.map { $0 + scrollOffset }
    }

    /// The ball shrinks faster than it travels and ends below the cutout's height.
    var avatarRadius: CGFloat {
        let start = Theme.profileHeader.avatarSize / 2
        return start + (islandHeight / 2 - 4 - start) * pow(mergeProgress, 0.75)
    }

    /// One to one with the scroll, the same as the React Native app: the ball is pinned to the content.
    var avatarCenterY: CGFloat {
        max(avatarRestMidY - avatarTravel * mergeProgress, islandCenterY)
    }

    /// The toolbar title's centre line, where the flying name lands.
    var toolbarCenterY: CGFloat {
        statusBarInset + Theme.toolbarTitle.barCenter
    }

    func updateStatusBarInset(_ value: CGFloat) {
        guard value > 0 else { return }
        statusBarInset = value
    }

    func reportScrollOffset(_ value: CGFloat) {
        guard value.isFinite else { return }
        scrollOffset = value
    }

    func reportAvatarMidY(_ value: CGFloat) {
        guard value > 0 else { return }
        avatarMidY = value
    }

    func reportNameMidY(_ value: CGFloat) {
        guard value > 0 else { return }
        nameMidY = value
    }
}
