//
//  ChatFlowLayout.swift
//  Bloom
//

import UIKit

/// Flow layout that can pin a visible row while rows are inserted or removed before it.
final class ChatFlowLayout: UICollectionViewFlowLayout {
    struct InsertAnchor {
        let index: Int
        let oldOffset: CGFloat
        let oldMinY: CGFloat
        let token: Int
    }

    private struct Anchor {
        let indexPath: IndexPath
        let distanceFromOffset: CGFloat
    }

    private var anchor: Anchor?
    private var generation = 0

    @discardableResult
    func preserveAnchor(at indexPath: IndexPath, distanceFromOffset: CGFloat) -> Int {
        generation += 1
        anchor = Anchor(indexPath: indexPath, distanceFromOffset: distanceFromOffset)
        return generation
    }

    func clearPreservedAnchor(_ token: Int) {
        guard token == generation else { return }
        anchor = nil
    }

    override func targetContentOffset(forProposedContentOffset proposedContentOffset: CGPoint) -> CGPoint {
        guard let anchor, let attributes = layoutAttributesForItem(at: anchor.indexPath) else {
            return super.targetContentOffset(forProposedContentOffset: proposedContentOffset)
        }
        return CGPoint(x: proposedContentOffset.x, y: attributes.frame.minY - anchor.distanceFromOffset)
    }
}
