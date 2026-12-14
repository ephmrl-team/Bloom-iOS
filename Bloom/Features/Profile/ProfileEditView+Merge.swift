//
//  ProfileEditView+Merge.swift
//  Bloom
//

import SwiftUI
import UIKit

extension ProfileEditView {
    /// Top inset of the status bar: 59 pt or more means a Dynamic Island, 47 pt means a notch.
    var statusBarInset: CGFloat {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)?
            .safeAreaInsets.top ?? 47
    }

    var hasIsland: Bool {
        statusBarInset >= 59
    }

    var islandHeight: CGFloat {
        hasIsland ? Theme.profileHeader.islandHeight : Theme.profileHeader.notchHeight
    }

    var cutoutWidth: CGFloat {
        hasIsland ? Theme.profileHeader.islandWidth : Theme.profileHeader.notchWidth
    }

    var islandCenterY: CGFloat {
        hasIsland ? islandHeight / 2 + statusBarInset / 4 : islandHeight / 2
    }

    var gooeyIslandSize: CGSize {
        guard hasIsland else {
            return CGSize(width: cutoutWidth, height: islandHeight + 9)
        }
        return CGSize(width: cutoutWidth - 10, height: islandHeight + 7.5)
    }

    var avatarRestMidY: CGFloat {
        restMidY ?? 0
    }

    var scrollOffset: CGFloat {
        guard let scrollValue else { return 0 }
        return scrollValue - (scrollBaseline ?? scrollValue)
    }

    var avatarTravel: CGFloat {
        max(avatarRestMidY - islandCenterY, 1)
    }

    var mergeProgress: CGFloat {
        min(max(scrollOffset / avatarTravel, 0), 1)
    }

    var avatarRadius: CGFloat {
        let start = Theme.profileHeader.avatarSize / 2
        let end = islandHeight / 2 - 4
        return start + (end - start) * pow(mergeProgress, 0.75)
    }

    var avatarCenterY: CGFloat {
        max(avatarRestMidY - avatarTravel * mergeProgress, islandCenterY)
    }
}
