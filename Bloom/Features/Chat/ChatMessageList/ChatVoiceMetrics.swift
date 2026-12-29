//
//  ChatVoiceMetrics.swift
//  Bloom
//

import CoreGraphics

/// Precomputed frames of a voice message bubble.
struct ChatVoiceMetrics: Equatable {
    let playFrame: CGRect
    let waveformFrame: CGRect
    let durationFrame: CGRect
}
