//
//  PreviewVideoLayerView.swift
//  Bloom
//

import AVFoundation
import UIKit

/// Layer-backed host for the silent looping video in the full-screen preview.
final class PreviewVideoLayerView: UIView {
    override static var layerClass: AnyClass {
        AVPlayerLayer.self
    }

    var playerLayer: AVPlayerLayer? {
        layer as? AVPlayerLayer
    }
}
