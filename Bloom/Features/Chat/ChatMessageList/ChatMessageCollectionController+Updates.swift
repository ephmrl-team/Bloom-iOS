//
//  ChatMessageCollectionController+Updates.swift
//  Bloom
//

import UIKit

extension ChatMessageCollectionController {
    func apply(
        rows sourceRows: [MessageRow],
        appearing newAppearing: Set<UUID>,
        seenID newSeenID: Int,
        force: Bool
    ) {
        let newRows = sourceRows.reversed()
        appearing = newAppearing
        let status = Self.statusIDs(in: newRows, seenID: newSeenID)
        lastOwnID = status.lastOwn
        lastReadOwnID = status.lastReadOwn
        guard force || newSeenID != seenID || !newRows.elementsEqual(rows) else { return }
        let oldRows = rows
        let sameStructure = newRows.count == oldRows.count
            && zip(newRows, oldRows).allSatisfy { $0.id == $1.id }
        let wasAtBottom = !hasPositioned
            || collectionView.contentOffset.y <= -collectionView.contentInset.top + 4
        if sameStructure, !force {
            applyInPlace(newRows, seenID: newSeenID)
        } else if oldRows.isEmpty || collectionView.bounds.width <= 0 {
            reload(newRows, seenID: newSeenID)
        } else if let inserted = insertionIndexes(old: oldRows, new: newRows, wasAtBottom: wasAtBottom) {
            // Older pages land at the far end: the shift is offscreen and the offset never moves.
            insert(newRows, seenID: newSeenID, at: inserted)
        } else {
            reload(newRows, seenID: newSeenID)
        }
        if collectionView.contentSize.height <= collectionView.bounds.height {
            loadOlderIfNeeded()
        }
        updateStickyDay()
    }

    private func applyInPlace(_ newRows: Rows, seenID newSeenID: Int) {
        seenID = newSeenID
        rows = newRows
        feed.rebuild(rows: newRows, width: collectionView.bounds.width)
        // A pending message is confirmed while its insert is still animating: re-laying out now
        // would snap the shift, so only the cells are refreshed.
        refreshVisibleCells(invalidate: insertDepth == 0)
    }

    private func insert(
        _ newRows: Rows,
        seenID newSeenID: Int,
        at inserted: [IndexPath]
    ) {
        insertDepth += 1
        let updates = {
            self.seenID = newSeenID
            self.rows = newRows
            self.feed.rebuild(rows: newRows, width: self.collectionView.bounds.width)
            self.collectionView.insertItems(at: inserted)
        }
        let finish: (Bool) -> Void = { _ in
            self.insertDepth -= 1
            if !self.hasPositioned {
                self.collectionView.setContentOffset(
                    CGPoint(x: 0, y: -self.collectionView.contentInset.top),
                    animated: false
                )
                self.hasPositioned = true
            }
            // Grouping and the read receipt move between rows on every insert. No invalidation:
            // the batch already asked for the new sizes, and invalidating mid-scroll stops it.
            self.refreshVisibleCells(invalidate: false)
        }
        // No `performWithoutAnimation`: it disables Core Animation actions for the whole transaction
        // and kills the scroll's deceleration at the load point.
        collectionView.performBatchUpdates(updates, completion: finish)
    }

    private func reload(_ newRows: Rows, seenID newSeenID: Int) {
        seenID = newSeenID
        rows = newRows
        feed.rebuild(rows: newRows, width: collectionView.bounds.width)
        reloadPreservingPosition()
    }

    private func refreshVisibleCells(invalidate: Bool = true) {
        // A pending message turning into the server one keeps its cell: reloading would cancel the
        // appearance animation mid-flight.
        for cell in collectionView.visibleCells {
            guard let indexPath = collectionView.indexPath(for: cell), indexPath.item < rows.count
            else { continue }
            configure(cell, row: row(at: indexPath.item), at: indexPath.item)
        }
        if invalidate {
            if isScrolling {
                needsRelayout = true
            } else {
                collectionView.collectionViewLayout.invalidateLayout()
            }
        }
    }

    var isScrolling: Bool {
        collectionView.isDragging || collectionView.isDecelerating
    }

    /// Rows are newest first. The pill marks the newest own message and, while that one is unread,
    /// the newest read one as well.
    private static func statusIDs(in rows: some Sequence<MessageRow>, seenID: Int) -> (lastOwn: Int, lastReadOwn: Int) {
        var lastOwn = 0
        var lastReadOwn = 0
        for row in rows {
            guard case let .message(item, _, _) = row, item.me else { continue }
            if lastOwn == 0 {
                lastOwn = item.id
            }
            if lastReadOwn == 0, item.seenAt != nil || (item.id > 0 && item.id <= seenID) {
                lastReadOwn = item.id
            }
            if lastOwn != 0, lastReadOwn != 0 {
                break
            }
        }
        return (lastOwn, lastReadOwn)
    }

    /// The scroll settled: apply a layout invalidation that was skipped mid-scroll.
    func finishScrolling() {
        if needsRelayout {
            needsRelayout = false
            collectionView.collectionViewLayout.invalidateLayout()
        }
        scheduleStickyHide()
    }

    func reloadPreservingPosition() {
        let insetTop = collectionView.contentInset.top
        let wasAtBottom = !hasPositioned || collectionView.contentOffset.y <= -insetTop + 4
        let distance = max(0, collectionView.contentOffset.y + insetTop)
        collectionView.reloadData()
        collectionView.layoutIfNeeded()
        let targetY = wasAtBottom ? -collectionView.contentInset.top : -collectionView.contentInset.top + distance
        collectionView.setContentOffset(CGPoint(x: 0, y: targetY), animated: false)
        if wasAtBottom {
            hasPositioned = true
        }
        updateStickyDay()
    }
}
