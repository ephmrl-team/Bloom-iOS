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
        guard hasPositioned, isPinnedToBottom else {
            setInset(inset)
            return
        }
        let target = CGPoint(x: 0, y: -inset.top)
        if animated, let keyboard {
            // Same duration and curve as the keyboard, so the last message stays on its edge.
            bottomScroll.cancel(runCompletion: true)
            setInset(inset)
            isAnimatingInset = true
            keyboard.animateWithKeyboard { [weak self] in
                self?.collectionView.contentOffset = target
            } completion: { [weak self] _ in
                self?.isAnimatingInset = false
            }
        } else if collectionView.isTracking || collectionView.isDecelerating {
            bottomScroll.cancel(runCompletion: true)
            setInset(inset)
            collectionView.contentOffset = target
        } else {
            animateOffset(to: target, inset: inset, shrinking: inset.top < collectionView.contentInset.top)
        }
    }

    /// Picker open grows the composer's room on the same smooth spring as the composer and sheet.
    func applyInsetsForPickerOpen() {
        let hold = keyboard?.frozenPadding(viewportBottom: viewportBottom - bottomInset) ?? 0
        let inset = UIEdgeInsets(top: bottomInset + hold, left: 0, bottom: topInset, right: 0)
        guard collectionView.contentInset != inset else { return }
        guard hasPositioned, isPinnedToBottom else {
            setInset(inset)
            return
        }
        let target = -inset.top
        if collectionView.isTracking || collectionView.isDecelerating {
            bottomScroll.cancel(runCompletion: true)
            setInset(inset)
            collectionView.contentOffset.y = target
            return
        }
        bottomScroll.cancel(runCompletion: true)
        setInset(inset)
        isAnimatingInset = true
        let duration = keyboard?.animationDuration ?? 0.25
        bottomScroll.animate(to: target, duration: duration, damping: 2 * .pi) { [weak self] in
            self?.isAnimatingInset = false
        }
    }

    /// Picker close shrinks the composer's room: move the content on the same smooth spring first
    /// and hand the smaller inset back on completion, so the feed never clamps mid-animation.
    func applyInsetsForPickerRelease() {
        let hold = keyboard?.frozenPadding(viewportBottom: viewportBottom - bottomInset) ?? 0
        let inset = UIEdgeInsets(top: bottomInset + hold, left: 0, bottom: topInset, right: 0)
        guard collectionView.contentInset != inset else { return }
        guard hasPositioned, isPinnedToBottom else {
            setInset(inset)
            return
        }
        let target = -inset.top
        if collectionView.isTracking || collectionView.isDecelerating {
            bottomScroll.cancel(runCompletion: true)
            setInset(inset)
            collectionView.contentOffset.y = target
            return
        }
        bottomScroll.cancel(runCompletion: true)
        isAnimatingInset = true
        let duration = keyboard?.animationDuration ?? 0.25
        bottomScroll.animate(to: target, duration: duration, damping: 2 * .pi) { [weak self] in
            self?.isAnimatingInset = false
            self?.setInset(inset)
        }
    }

    private func animateOffset(to target: CGPoint, inset: UIEdgeInsets, shrinking: Bool) {
        if shrinking {
            // A shrinking inset clamps the offset to the new bottom before the animation starts,
            // so the feed would jump. Move the content first and hand the room back afterwards.
            bottomScroll.animate(to: target.y, duration: 0.28) { [weak self] in
                self?.setInset(inset)
            }
        } else {
            // A growing composer changes the inset in one layout pass; move the last message with
            // the same curve the composer's height animates over instead of jumping.
            setInset(inset)
            bottomScroll.animate(to: target.y, duration: 0.2)
        }
    }

    private func setInset(_ inset: UIEdgeInsets) {
        collectionView.contentInset = inset
        collectionView.scrollIndicatorInsets = inset
    }
}
