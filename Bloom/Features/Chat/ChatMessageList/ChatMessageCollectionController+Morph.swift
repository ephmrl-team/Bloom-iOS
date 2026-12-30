//
//  ChatMessageCollectionController+Morph.swift
//  Bloom
//

import UIKit

/// An update that arrived while the typing morph was animating; replayed when it finishes.
struct PendingMorphUpdate {
    let state: ChatMessageCollectionController.ApplyState
}

extension ChatMessageCollectionController {
    /// Waits one frame so the new row height and the message's metrics are measured, then starts
    /// the message transform and the row-height animation in the same pass.
    func animateTypingMorph(wasAtBottom: Bool) {
        DispatchQueue.main.async { [weak self] in
            guard let self, self.typingMorph.isAnimating else { return }
            let oldOffset = self.collectionView.contentOffset.y
            let anchor = self.morphAnchor(wasAtBottom: wasAtBottom)
            self.startVisibleTypingMorphs()
            UIView.animate(
                withDuration: ChatBubbleLayout.typingMorphDuration,
                delay: 0,
                usingSpringWithDamping: 1,
                initialSpringVelocity: 0,
                options: [.beginFromCurrentState, .allowUserInteraction]
            ) {
                self.collectionView.collectionViewLayout.invalidateLayout()
                self.collectionView.layoutIfNeeded()
                self.preserveMorphAnchor(anchor.index, oldOffset: oldOffset, oldMinY: anchor.minY)
            } completion: { _ in
                self.finishTypingMorph(wasAtBottom: wasAtBottom)
            }
        }
    }

    private func finishTypingMorph(wasAtBottom: Bool) {
        typingMorph.finishAnimating()
        if wasAtBottom {
            collectionView.setContentOffset(CGPoint(x: 0, y: -collectionView.contentInset.top), animated: false)
        }
        flushMorphUpdate()
    }

    private func morphAnchor(wasAtBottom: Bool) -> (index: Int?, minY: CGFloat?) {
        guard !wasAtBottom, let anchor = firstVisibleIndex() else { return (nil, nil) }
        let minY = collectionView.layoutAttributesForItem(
            at: IndexPath(item: anchor, section: 0)
        )?.frame.minY
        return (anchor, minY)
    }

    /// The morphing row sits at index 0; its height change shifts every row above it. Move the
    /// offset with the same spring so a reader scrolled up keeps the visible rows in place.
    private func preserveMorphAnchor(_ anchor: Int?, oldOffset: CGFloat, oldMinY: CGFloat?) {
        guard let anchor, let oldMinY, !isScrolling else { return }
        let newMinY = collectionView.layoutAttributesForItem(
            at: IndexPath(item: anchor, section: 0)
        )?.frame.minY ?? oldMinY
        let delta = newMinY - oldMinY
        guard abs(delta) > 0.5 else { return }
        collectionView.contentOffset.y = oldOffset + delta
    }

    func startVisibleTypingMorphs() {
        for cell in collectionView.visibleCells {
            (cell as? ChatMessageCell)?.startTypingMorph()
        }
    }

    /// A push keeps the feed alive in the stack: settle an in-flight or pending morph so updates
    /// are not stuck coalescing while the screen is hidden.
    func cancelTypingMorphOnDisappear() {
        typingMorph.cancel()
        cancelVisibleTypingMorphs()
        flushMorphUpdate()
        guard typingMorph.isActive else { return }
        typingMorph.cancel()
        cancelVisibleTypingMorphs()
    }

    /// Runs a morph that waited for a scroll or an insert to settle.
    func startPendingMorphIfPossible() {
        guard typingMorph.isWaiting, !isScrolling, insertDepth == 0 else { return }
        typingMorph.startAnimating()
        let wasAtBottom = !hasPositioned
            || collectionView.contentOffset.y <= -collectionView.contentInset.top + 4
        animateTypingMorph(wasAtBottom: wasAtBottom)
    }

    /// The scroll settled: apply a layout invalidation that was skipped mid-scroll.
    func finishScrolling() {
        if typingMorph.isWaiting {
            // The morph's own animation invalidates the layout; invalidating here would snap the
            // row height first and leave the transform without a layout animation.
            needsRelayout = false
        } else if needsRelayout {
            needsRelayout = false
            collectionView.collectionViewLayout.invalidateLayout()
        }
        startPendingMorphIfPossible()
        scheduleStickyHide()
    }

    private func cancelVisibleTypingMorphs() {
        for cell in collectionView.visibleCells {
            guard let cell = cell as? ChatMessageCell, cell.isTypingMorphing else { continue }
            cell.cancelTypingMorph()
        }
        collectionView.collectionViewLayout.invalidateLayout()
        collectionView.layoutIfNeeded()
    }

    private func flushMorphUpdate() {
        guard let pending = typingMorph.takePendingUpdate() else { return }
        apply(pending.state)
    }
}
