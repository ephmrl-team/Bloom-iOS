//
//  ChatReplySwipeMetricsTests.swift
//  Bloom
//

@testable import Bloom
import CoreGraphics
import Testing
import UIKit

struct ChatReplySwipeMetricsTests {
    @Test func followsTheFingerLeftUpToTheTrigger() {
        #expect(ChatReplySwipeMetrics.translation(for: 0) == 0)
        #expect(ChatReplySwipeMetrics.translation(for: 32) == 0)
        #expect(ChatReplySwipeMetrics.translation(for: -32) == -32)
        #expect(ChatReplySwipeMetrics.translation(for: -64) == -64)
        #expect(!ChatReplySwipeMetrics.isTriggered(-63.9))
        #expect(ChatReplySwipeMetrics.isTriggered(-64))
    }

    @Test func resistsDraggingPastTheTrigger() {
        let pastTrigger = ChatReplySwipeMetrics.translation(for: -120)
        let farPast = ChatReplySwipeMetrics.translation(for: -1000)

        #expect(pastTrigger < -64)
        #expect(pastTrigger > -120)
        #expect(farPast < pastTrigger)
        #expect(farPast > -(64 + ChatReplySwipeMetrics.maxOverscroll))
    }

    @Test func ignoresRightSwipeAndTriggersLeft() {
        #expect(ChatReplySwipeMetrics.translation(for: 32) == 0)
        #expect(ChatReplySwipeMetrics.translation(for: 1000) == 0)
        #expect(ChatReplySwipeMetrics.translation(for: -32) == -32)
        #expect(ChatReplySwipeMetrics.translation(for: -120) < -64)
        #expect(ChatReplySwipeMetrics.translation(for: -120) > -(64 + ChatReplySwipeMetrics.maxOverscroll))
        #expect(!ChatReplySwipeMetrics.isTriggered(-63.9))
        #expect(ChatReplySwipeMetrics.isTriggered(-64))
    }

    @Test func indicatorStartsAt26AndGrowsTo32() {
        #expect(ChatReplySwipeMetrics.seedSize == 26)
        #expect(ChatReplySwipeMetrics.indicatorSide(progress: 0) == 26)
        #expect(ChatReplySwipeMetrics.indicatorSide(progress: 1) == 32)
        #expect(ChatReplySwipeMetrics.iconProgress(progress: 0) == 0)
        #expect(ChatReplySwipeMetrics.iconProgress(progress: 1) == 1)
    }

    @Test func progressAndIconClamp() {
        #expect(ChatReplySwipeMetrics.progress(for: -32) == 0.5)
        #expect(ChatReplySwipeMetrics.progress(for: -200) == 1)
        #expect(ChatReplySwipeMetrics.progress(for: 32) == 0.5)
        #expect(ChatReplySwipeMetrics.progress(for: 200) == 1)
        #expect(ChatReplySwipeMetrics.iconProgress(progress: -1) == 0)
        #expect(ChatReplySwipeMetrics.iconProgress(progress: 2) == 1)
    }

    @Test func arrowBlurFadesOutAsItSharpens() {
        #expect(ChatReplySwipeMetrics.arrowBlurRadius(progress: 0) == ChatReplySwipeMetrics.arrowMaxBlurRadius)
        #expect(ChatReplySwipeMetrics.arrowBlurRadius(progress: 0.5) == 4)
        #expect(ChatReplySwipeMetrics.arrowBlurRadius(progress: 1) == 0)
        #expect(ChatReplySwipeMetrics.arrowBlurRadius(progress: 2) == 0)
    }

    @Test func indicatorStartsCenteredInSeed() {
        let size = CGSize(width: 390, height: 844)
        let seed = ChatReplySwipeMetrics.seedFrame(in: size, centerY: 420)
        let start = ChatReplySwipeMetrics.indicatorFrame(
            in: size,
            centerY: 420,
            bubbleMaxX: 310,
            progress: 0
        )

        #expect(start.width == 26)
        #expect(start.midX == seed.midX)
        #expect(start.midY == 420)
    }

    @Test func indicatorCentersInGapBetweenBubbleAndFrame() {
        let size = CGSize(width: 390, height: 844)
        let full = ChatReplySwipeMetrics.indicatorFrame(
            in: size,
            centerY: 420,
            bubbleMaxX: 310,
            progress: 1
        )
        let shifted = ChatReplySwipeMetrics.indicatorFrame(
            in: size,
            centerY: 420,
            bubbleMaxX: 250,
            progress: 1
        )

        #expect(full.width == 32)
        #expect(full.height == 32)
        #expect(abs(full.midX - 350) < 0.001)
        #expect(full.midY == 420)
        #expect(abs(shifted.midX - 320) < 0.001)
    }

    @Test func seedRectangleSitsBehindTheRightFrame() {
        let frame = ChatReplySwipeMetrics.seedFrame(in: CGSize(width: 390, height: 844), centerY: 420)

        #expect(frame.width == 25)
        #expect(frame.height == ChatReplySwipeMetrics.indicatorSize * 2)
        #expect(abs(frame.minX - 391) < 0.001)
        #expect(abs(frame.maxX - 416) < 0.001)
        #expect(frame.midY == 420)
    }

    @Test func arrowContrastsTriggeredAccentIncludingMonochrome() {
        let traits = [
            UITraitCollection(userInterfaceStyle: .light),
            UITraitCollection(userInterfaceStyle: .dark),
        ]
        for accent in [AppAccent.black, .blue] {
            let arrow = ChatReplySwipeMetrics.arrowTint(isTriggered: true, accent: accent)
            let background = ChatReplySwipeMetrics.indicatorTint(isTriggered: true, accent: accent)
            for trait in traits {
                let arrowLuminance = luminance(arrow, traits: trait)
                let backgroundLuminance = luminance(background, traits: trait)
                #expect(abs(arrowLuminance - backgroundLuminance) > 0.3)
            }
        }
    }

    private func luminance(_ color: UIColor, traits: UITraitCollection) -> CGFloat {
        let resolved = color.resolvedColor(with: traits)
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        resolved.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        return 0.2126 * red + 0.7152 * green + 0.0722 * blue
    }
}
