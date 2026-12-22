//
//  ChatLinkPreviewMetrics.swift
//  Bloom
//

import CoreGraphics

/// Frames of the link preview card inside a bubble. Text, image and time frames are relative to the card.
struct ChatLinkPreviewMetrics: Equatable {
    let cardFrame: CGRect
    let titleFrame: CGRect?
    let descriptionFrame: CGRect?
    let siteFrame: CGRect?
    let imageFrame: CGRect?
    let timePillFrame: CGRect
}
