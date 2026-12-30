//
//  ChatListLayout.swift
//  Bloom
//

import UIKit

/// Fixed row metrics: the chat list never measures or lays out text while scrolling.
enum ChatListLayout {
    static let rowHeight: CGFloat = 80
    static let horizontalInset: CGFloat = Theme.spacing.lg
    static let avatarSize: CGFloat = AvatarSize.lg.dimension
    static let verticalTop: CGFloat = Theme.spacing.md
    static let avatarTrailing: CGFloat = Theme.spacing.lg
    static let contentX: CGFloat = horizontalInset + avatarSize + avatarTrailing
    static let nameSpacing: CGFloat = Theme.spacing.sm - 2
    static let trailingGap: CGFloat = Theme.spacing.xs
    static let secondTrailingGap: CGFloat = Theme.spacing.xs - 1
    static let mutedIconSize: CGFloat = 16
    static let pinIconSize: CGFloat = 17
    static let muteSpacing: CGFloat = Theme.spacing.micro
    static let typingSpacing: CGFloat = Theme.spacing.micro
    static let typingDotsSize = CGSize(width: 26, height: 6)
    static let recordingWaveformSize = CGSize(width: 14, height: 14)
    static let accessorySize = CGSize(width: 22, height: 22)

    static let nameFont = rounded(size: 17, weight: .semibold)
    static let timeFont = rounded(size: 14, weight: .medium)
    static let messageFont = rounded(size: 15, weight: .medium)
    static let badgeFont = rounded(size: 12, weight: .bold)

    static let secondRowY: CGFloat = verticalTop + nameFont.lineHeight + nameSpacing

    private static func rounded(size: CGFloat, weight: UIFont.Weight) -> UIFont {
        let font = UIFont.systemFont(ofSize: size, weight: weight)
        guard let descriptor = font.fontDescriptor.withDesign(.rounded) else { return font }
        return UIFont(descriptor: descriptor, size: size)
    }
}
