//
//  ChatMediaMetrics.swift
//  Bloom
//

import CoreGraphics

/// Inner frames of the photo/video tiles inside a media bubble.
struct ChatMediaMetrics: Equatable {
    let tiles: [CGRect]
    let timePillFrame: CGRect
}
