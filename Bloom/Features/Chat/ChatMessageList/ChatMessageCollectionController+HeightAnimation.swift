//
//  ChatMessageCollectionController+HeightAnimation.swift
//  Bloom
//

import BloomCore
import UIKit

extension ChatMessageCollectionController {
    func visibleRowHeights() -> [MessageRow.RowID: CGFloat] {
        let width = collectionView.bounds.width
        guard width > 0 else { return [:] }
        var heights: [MessageRow.RowID: CGFloat] = [:]
        for indexPath in collectionView.indexPathsForVisibleItems where indexPath.item < rows.count {
            let visibleRow = row(at: indexPath.item)
            heights[visibleRow.id] = feed.height(for: visibleRow, width: width)
        }
        return heights
    }

    func hasVisibleHeightChange(from old: [MessageRow.RowID: CGFloat]) -> Bool {
        let width = collectionView.bounds.width
        guard width > 0 else { return false }
        for indexPath in collectionView.indexPathsForVisibleItems where indexPath.item < rows.count {
            let visibleRow = row(at: indexPath.item)
            guard let oldHeight = old[visibleRow.id] else { continue }
            if abs(feed.height(for: visibleRow, width: width) - oldHeight) > 0.5 {
                return true
            }
        }
        return false
    }

    func animateHeightChange() {
        refreshVisibleCells(invalidate: false)
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            guard collectionView.window != nil, !isScrolling, insertDepth == 0 else {
                collectionView.collectionViewLayout.invalidateLayout()
                return
            }
            UIView.animate(
                withDuration: 0.28,
                delay: 0,
                usingSpringWithDamping: 1,
                initialSpringVelocity: 0,
                options: [.allowUserInteraction, .beginFromCurrentState]
            ) {
                self.collectionView.collectionViewLayout.invalidateLayout()
                self.collectionView.layoutIfNeeded()
            }
        }
    }
}
