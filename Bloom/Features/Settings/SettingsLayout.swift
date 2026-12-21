//
//  SettingsLayout.swift
//  Bloom
//

import SwiftUI

/// Metrics used only by the Settings tab; everything shared lives in `Theme`.
enum SettingsLayout {
    static let sectionSpacing: CGFloat = 24

    static let rowVerticalInset: CGFloat = 12
    static let rowHorizontalInset: CGFloat = 16
    /// Minimum row content height; icon-less rows match rows with a leading badge.
    static let rowMinHeight: CGFloat = badgeSize
    static let rowHeight: CGFloat = rowMinHeight + rowVerticalInset * 2
    static let rowIconSpacing: CGFloat = 16
    static let rowFontSize: CGFloat = 17
    static let valueFontSize: CGFloat = 16
    static let chevronSize: CGFloat = 18
    static let menuChevronSpacing: CGFloat = 6
    static let separatorLeading: CGFloat = badgeSize + rowIconSpacing

    static let topContentMargin: CGFloat = 16

    static let badgeSize: CGFloat = 30
    static let badgeRadius: CGFloat = 10
    static let badgeIconSize: CGFloat = 24
    static let iconHighlightOpacity: Double = 0.55
    static let iconHighlightRadius: CGFloat = 0.5
    static let iconShadeOpacity: Double = 0.16
    static let iconShadeRadius: CGFloat = 1.5
    static let iconShadeOffset: CGFloat = -0.5

    static let profileAspectRatio: CGFloat = 16.0 / 9.0
    static let profileInset: CGFloat = 16
    static let profileAvatarSpacing: CGFloat = 16
    static let profileNameFontSize: CGFloat = 18
    static let profileUsernameFontSize: CGFloat = 15
    static let profileNameSpacing: CGFloat = 2
    static let profileChevronSize: CGFloat = 22
    /// The card chevron sits 4 pt further from the edge than the rest of the footer.
    static let profileTrailingInset: CGFloat = 20
    static let profileChevronOpacity: Double = 0.5
    static let profileInitialsFontSize: CGFloat = 96
    static let profileInitialsOpacity: Double = 0.9
    static let profileBlurRadius: CGFloat = 12
    /// The footer band: the avatar plus its 16 pt insets above and below; the blur covers exactly it.
    static let profileFooterHeight: CGFloat = AvatarSize.mdLarge.dimension + profileInset * 2
    static let profileBlurDimmingAlpha: Double = 0.5
    static let profileBorderWidth: CGFloat = 1
    static let profileBorderOpacity: Double = 0.1

    static let selectionMarkSize: CGFloat = 20
    static let selectionMarkInnerSize: CGFloat = 10
    static let selectionMarkLineWidth: CGFloat = 1.5

    static let appearanceSwatchSize: CGFloat = 30
    static let appearanceSwatchCellSize: CGFloat = 40
    static let appearanceSwatchSelectedScale: CGFloat = 1.2
    static let appearanceSwatchSpacing: CGFloat = 8
    static let appearanceAccentSpacing: CGFloat = 12
    static let appearanceSwatchShadowRadius: CGFloat = 16
    static let appearanceSwatchShadowOpacity: Double = 0.16
    static let appearanceSwatchShadowSpread: CGFloat = 4
    static let appearanceRowHeight: CGFloat = 52
    static let appearanceIconSize: CGFloat = 28
    static let appearanceSeparatorHeight: CGFloat = 1
    static let appearanceCardBorderWidth: CGFloat = 1

    static let mnemonicRowHeight: CGFloat = 48
    static let phraseWordFontSize: CGFloat = 20
    static let phraseFooterHeight: CGFloat = 54
    /// Captions under a settings block.
    static let captionFontSize: CGFloat = 15
    /// Side inset of the caption under the phrase block.
    static let captionInset: CGFloat = 14
    /// Gap between a block and the caption under it, and between a section label and its field.
    static let captionSpacing: CGFloat = 10
    /// Single buttons in Settings are always at least 52 pt tall.
    static let actionButtonHeight: CGFloat = 52
    static let actionButtonFontSize: CGFloat = 18
    static let keyFontSize: CGFloat = 16
    static let keyRowHeight: CGFloat = 52
    static let keyRowInset: CGFloat = 18
    static let copyIconSize: CGFloat = 24
    static let fingerprintEmojiSpacing: CGFloat = 24
    static let fingerprintCaptionFontSize: CGFloat = 15
    static let aboutLogoSize: CGFloat = 54
    static let aboutLogoRadius: CGFloat = 16
    static let aboutTitleFontSize: CGFloat = 20
    static let storageTubeHeight: CGFloat = 64
    static let storageTubeInset: CGFloat = 8
    static let storageTubeGap: CGFloat = 4
    static let storageTubeTotalFontSize: CGFloat = 30
    static let storageTubeCaptionFontSize: CGFloat = 15
    static let storageTubeFillDuration: Double = 0.9
    static let storageTubeHighlightOpacity: Double = 0.22
    static let storageLegendDotSize: CGFloat = 8

    static let storageHeroHeight: CGFloat = 92
    static let storageHeroTotalFontSize: CGFloat = 30
    static let storageHeroCompactTotalFontSize: CGFloat = 26
    static let storageHeroCaptionFontSize: CGFloat = 16
    static let storageDotSize: CGFloat = 5
    static let storageDotSpacing: CGFloat = 4
    static let storageDotRows: Int = 7
    static let storageDotsColumns: Int = 23
    static let storageDotsRows: Int = 10
    static let storageDotsSpacing: CGFloat = 6
    static let storageDotsInset: CGFloat = 24
    static let storageProgressHeight: CGFloat = 8
    static let storageProgressFontSize: CGFloat = 17
    static let storageMetaFontSize: CGFloat = 15
    static let storageCategoryBadgeSize: CGFloat = 26
    static let storageCategoryCheckSize: CGFloat = 16
    static let storageCategoryCheckStroke: CGFloat = 2.2 * (storageCategoryCheckSize / 12)
    static let storageCategoryBorderWidth: CGFloat = 2
    static let storageCategoryRowHeight: CGFloat = 54
    static let storageCategoryAnimationDuration: Double = 0.25
    static let storageCategoryFontSize: CGFloat = 17
    static let storageCategoryDimOpacity: Double = 0.5
    static let storageDotsDimOpacity: Double = 0.25
    static let storageActionFontSize: CGFloat = 17
    static let storageActionHeight: CGFloat = 56

    static let serverChartAspectRatio: CGFloat = 16 / 9
    static let serverLeftBlurWidth: CGFloat = 50
    static let serverHistoryLimit: Int = 40
    static let serverBarWidth: CGFloat = 6
    static let serverBarSpacing: CGFloat = 6
    static let serverBarBleed: CGFloat = 36
    static let serverBarRadius: CGFloat = 3
    static let serverAxisFontSize: CGFloat = 12
    static let serverTitleFontSize: CGFloat = 18
    static let serverAddressFontSize: CGFloat = 16
    static let serverLatencyFontSize: CGFloat = 18
    static let serverInfoFontSize: CGFloat = 16

    /// Bottom scroll edge inset; the tab bar's own safe area handles the floating bar.
    static let bottomContentMargin: CGFloat = 16
}
