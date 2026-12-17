//
//  ChatReplySwipeMetrics.swift
//  Bloom
//

import CoreGraphics
import Foundation
import SwiftUI
import UIKit

/// Geometry and rubber-band behaviour of the reply swipe.
enum ChatReplySwipeMetrics {
    static let triggerDistance: CGFloat = 64
    static let maxOverscroll: CGFloat = 28
    static let overscrollDamping: CGFloat = 0.28
    static let indicatorSize: CGFloat = 32
    static let seedSize: CGFloat = 26
    static let seedWidth: CGFloat = 25
    static let seedOutset: CGFloat = 26
    static let seedHeight: CGFloat = indicatorSize * 2
    static let seedCornerRadius: CGFloat = Theme.radius.xs
    static let containerSpacing: CGFloat = Theme.spacing.lg
    static let iconSize: CGFloat = 20
    static let arrowMaxBlurRadius: CGFloat = 8
    static let arrowBlurStep: CGFloat = 0.5
    static let settleDuration: TimeInterval = 0.32
    static let reduceMotionDuration: TimeInterval = 0.15
    static let tintDuration: TimeInterval = 0.2

    static func indicatorTint(isTriggered: Bool, accent: AppAccent) -> UIColor {
        isTriggered ? UIColor(accent.color) : UIColor(Theme.colors.glassTint)
    }

    static func arrowTint(isTriggered: Bool, accent: AppAccent) -> UIColor {
        isTriggered ? UIColor(accent.contentColor) : UIColor(Theme.colors.text)
    }

    static func translation(for rawDistance: CGFloat) -> CGFloat {
        let distance = max(0, -rawDistance)
        guard distance > triggerDistance else { return -distance }
        let extra = distance - triggerDistance
        let damped = maxOverscroll * (1 - exp(-extra * overscrollDamping / maxOverscroll))
        return -(triggerDistance + damped)
    }

    static func progress(for translation: CGFloat) -> CGFloat {
        clamped(abs(translation) / triggerDistance)
    }

    static func isTriggered(_ translation: CGFloat) -> Bool {
        abs(translation) >= triggerDistance
    }

    static func indicatorSide(progress: CGFloat) -> CGFloat {
        seedSize + (indicatorSize - seedSize) * clamped(progress)
    }

    static func iconProgress(progress: CGFloat) -> CGFloat {
        clamped((progress - 0.25) / 0.5)
    }

    static func arrowBlurRadius(progress: CGFloat) -> CGFloat {
        arrowMaxBlurRadius * (1 - clamped(progress))
    }

    static func clampedCenterY(_ centerY: CGFloat, top: CGFloat, bottom: CGFloat, size: CGFloat) -> CGFloat {
        let half = size / 2
        let lower = top + half
        let upper = max(lower, bottom - half)
        return min(max(centerY, lower), upper)
    }

    static func indicatorFrame(
        in size: CGSize,
        centerY: CGFloat,
        bubbleMaxX: CGFloat,
        progress: CGFloat
    ) -> CGRect {
        let clampedProgress = clamped(progress)
        let side = indicatorSide(progress: clampedProgress)
        let seedCenterX = seedFrame(in: size, centerY: centerY).midX
        let bubbleEdge = min(max(bubbleMaxX, 0), size.width)
        let gapCenterX = (bubbleEdge + size.width) / 2
        let approach = 1 - pow(1 - clampedProgress, 3)
        let centerX = seedCenterX + (gapCenterX - seedCenterX) * approach
        return CGRect(x: centerX - side / 2, y: centerY - side / 2, width: side, height: side)
    }

    static func seedFrame(in size: CGSize, centerY: CGFloat) -> CGRect {
        let originX = size.width - seedWidth + seedOutset
        return CGRect(x: originX, y: centerY - seedHeight / 2, width: seedWidth, height: seedHeight)
    }

    private static func clamped(_ value: CGFloat) -> CGFloat {
        min(1, max(0, value))
    }
}
