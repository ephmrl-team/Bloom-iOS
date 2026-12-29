//
//  QRCodeTrackingModel.swift
//  Bloom
//

import CoreGraphics
import Observation

/// Holds the live scanner rect outside `QRCodeScreenLayer` so tracking updates invalidate only
/// the scanner overlay, not the whole QR screen tree.
@Observable
@MainActor
final class QRCodeTrackingModel {
    var rect: CGRect?

    func update(_ newRect: CGRect) {
        guard let current = rect else {
            rect = newRect
            return
        }
        let factor: CGFloat = 0.75
        rect = CGRect(
            x: current.origin.x + (newRect.origin.x - current.origin.x) * factor,
            y: current.origin.y + (newRect.origin.y - current.origin.y) * factor,
            width: current.width + (newRect.width - current.width) * factor,
            height: current.height + (newRect.height - current.height) * factor
        )
    }

    func reset() {
        rect = nil
    }
}
