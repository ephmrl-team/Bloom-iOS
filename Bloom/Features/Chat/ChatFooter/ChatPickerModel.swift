//
//  ChatPickerModel.swift
//  Bloom
//

import CoreGraphics
import Observation
import Photos

/// Shared state between the chat composer, the custom picker sheet and the send button.
@Observable
@MainActor
final class ChatPickerModel {
    var isPresented = false
    var hasOpened = false
    var selectedAssets: [PHAsset] = []
    /// Whether closing the picker should bring the keyboard back.
    var restoresKeyboard = false
    var sheetOffset: CGFloat?
    var dragStartOffset: CGFloat?

    func beginDrag(collapsedOffset: CGFloat) -> CGFloat {
        let start = min(collapsedOffset, max(0, sheetOffset ?? collapsedOffset))
        dragStartOffset = start
        return start
    }

    func updateDrag(start: CGFloat, translation: CGFloat, collapsedOffset: CGFloat) {
        sheetOffset = min(collapsedOffset, max(0, start + translation))
    }

    func endDrag(
        start: CGFloat,
        translation: CGFloat,
        velocity: CGFloat,
        collapsedOffset: CGFloat
    ) -> CGFloat {
        dragStartOffset = nil
        if translation < -24 || velocity < -180 {
            return 0
        }
        if translation > 24 || velocity > 180 {
            return collapsedOffset
        }
        let projected = start + translation + velocity * 0.15
        return projected < collapsedOffset / 2 ? 0 : collapsedOffset
    }
}
