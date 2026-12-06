//
//  ChatMessageCollectionController+Insets.swift
//  Bloom
//

import UIKit

extension ChatMessageCollectionController {
    /// Keeps the last message on the composer's edge: the keyboard moves the inset and the offset
    /// together, and the menu hands the keyboard's room to the content instead.
    /// `animated` is true only for a keyboard frame; a growing composer is tracked per frame.
    func applyInsets(animated: Bool) {
        let hold = keyboard?.frozenPadding(viewportBottom: viewportBottom - bottomInset) ?? 0
        let inset = UIEdgeInsets(top: bottomInset + hold, left: 0, bottom: topInset, right: 0)
        guard collectionView.contentInset != inset else { return }
        let oldTop = collectionView.contentInset.top
        let atBottom = !hasPositioned || collectionView.contentOffset.y <= -oldTop + 4
        collectionView.contentInset = inset
        collectionView.scrollIndicatorInsets = inset
        guard hasPositioned, atBottom else { return }
        let target = CGPoint(x: 0, y: -inset.top)
        if animated, let keyboard {
            // Same duration and curve as the keyboard, so the last message stays on its edge.
            keyboard.animateWithKeyboard { [weak self] in
                self?.collectionView.contentOffset = target
            }
        } else if collectionView.isTracking || collectionView.isDecelerating {
            collectionView.contentOffset = target
        } else {
            // A growing composer changes the inset in one layout pass; move the last message with
            // the same 0.2 s the composer's height animates over instead of jumping.
            UIView.animate(withDuration: 0.2, delay: 0, options: [.beginFromCurrentState, .curveEaseInOut]) {
                self.collectionView.contentOffset = target
            }
        }
    }
}
