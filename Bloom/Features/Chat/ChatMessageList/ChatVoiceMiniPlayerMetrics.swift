//
//  ChatVoiceMiniPlayerMetrics.swift
//  Bloom
//

import CoreGraphics

/// Frames of the voice mini player controls inside the inset capsule.
struct ChatVoiceMiniPlayerMetrics {
    let capsuleFrame: CGRect
    let playFrame: CGRect
    let iconFrame: CGRect
    let ringFrame: CGRect
    let waveformFrame: CGRect
    let speedFrame: CGRect
    let closeFrame: CGRect
    let closeIconFrame: CGRect

    init(bounds: CGRect) {
        let height = ChatVoiceMiniPlayerView.height
        let width = max(0, bounds.width - Theme.spacing.lg * 2)
        capsuleFrame = CGRect(x: Theme.spacing.lg, y: 0, width: width, height: height)
        playFrame = CGRect(x: 0, y: 0, width: height, height: height)
        iconFrame = Self.centered(size: 24, in: playFrame)
        ringFrame = Self.centered(size: 22, in: playFrame)
        closeFrame = CGRect(x: width - height, y: 0, width: height, height: height)
        closeIconFrame = Self.centered(size: 18, in: closeFrame)
        speedFrame = CGRect(x: width - height * 2, y: 0, width: height, height: height)
        let waveformX = height + Theme.spacing.sm
        let waveformMaxX = speedFrame.minX - Theme.spacing.sm
        waveformFrame = CGRect(
            x: waveformX,
            y: (height - 24) / 2,
            width: max(0, waveformMaxX - waveformX),
            height: 24
        )
    }

    private static func centered(size: CGFloat, in rect: CGRect) -> CGRect {
        CGRect(
            x: (rect.width - size) / 2,
            y: (rect.height - size) / 2,
            width: size,
            height: size
        )
    }
}
