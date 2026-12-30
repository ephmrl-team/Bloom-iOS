//
//  ChatMessageCollectionController+Updates.swift
//  Bloom
//

import BloomCore
import UIKit

extension ChatMessageCollectionController {
    func apply(_ state: ApplyState) {
        if typingMorph.isActive {
            typingMorph.coalesce(state)
            return
        }
        appearing = state.appearing
        guard let change = prepare(state) else { return }
        let newRows = state.rows.reversed()
        let oldRows = rows
        seenID = state.seenID
        applyDiff(newRows, old: oldRows, force: state.force, change: change)
        if collectionView.contentSize.height <= collectionView.bounds.height {
            loadOlderIfNeeded()
        }
        updateStickyDay()
    }

    private func prepare(_ state: ApplyState) -> ChatFeedUpdate.RowChange? {
        let oldRevision = appliedRowRevision
        let rowsChanged = state.rowChange.revision != oldRevision
        guard state.force || state.refreshCells || state.seenID != seenID || rowsChanged else { return nil }
        appliedRowRevision = state.rowChange.revision
        let change = effectiveChange(state.rowChange, rowsChanged: rowsChanged, oldRevision: oldRevision)
        let newRows = state.rows.reversed()
        let status = Self.statusIDs(in: newRows, seenID: state.seenID)
        lastOwnID = status.lastOwn
        lastReadOwnID = status.lastReadOwn
        if typingRemoval.isRemoving, typingRemovalIndex(old: rows, new: newRows, change: change) == nil {
            // The feed changed under the fade (typing resumed or a message landed): drop the
            // pending delete and take the new state instead of deleting a stale row.
            typingRemoval.cancel()
        }
        return change
    }

    private func effectiveChange(
        _ rowChange: ChatFeedUpdate.RowChange,
        rowsChanged: Bool,
        oldRevision: Int
    ) -> ChatFeedUpdate.RowChange {
        if rowsChanged, rowChange.revision == oldRevision + 1 {
            return rowChange
        }
        if rowsChanged {
            return ChatFeedUpdate.RowChange(
                revision: rowChange.revision,
                updates: nil,
                removed: [],
                structureChanged: true,
                typingMorph: false
            )
        }
        return ChatFeedUpdate.RowChange(
            revision: rowChange.revision,
            updates: [],
            removed: [],
            structureChanged: false,
            typingMorph: false
        )
    }

    private func applyDiff(
        _ newRows: Rows,
        old oldRows: Rows,
        force: Bool,
        change: ChatFeedUpdate.RowChange
    ) {
        let wasAtBottom = !hasPositioned
            || collectionView.contentOffset.y <= -collectionView.contentInset.top + 4
        let scrollsToBottom = insertsOwnPendingMessage(newRows, old: oldRows)
        if sameStructure(newRows, old: oldRows, change: change), !force {
            applyInPlace(
                newRows,
                morphing: isTypingMorph(old: oldRows, new: newRows, change: change),
                wasAtBottom: wasAtBottom,
                change: change
            )
        } else if oldRows.isEmpty || collectionView.bounds.width <= 0 {
            reload(newRows, change: change, scrollsToBottom: scrollsToBottom)
        } else if let removed = typingRemovalIndex(old: oldRows, new: newRows, change: change) {
            beginTypingRemoval(newRows, at: removed, change: change)
        } else if let inserted = insertionIndexes(old: oldRows, new: newRows, change: change) {
            insert(newRows, at: inserted, change: change, wasAtBottom: wasAtBottom)
        } else {
            reload(newRows, change: change, scrollsToBottom: scrollsToBottom)
        }
    }

    private func sameStructure(
        _ newRows: Rows,
        old oldRows: Rows,
        change: ChatFeedUpdate.RowChange
    ) -> Bool {
        if newRows.count != oldRows.count {
            return false
        }
        if change.updates != nil, !change.structureChanged {
            return true
        }
        return zip(newRows, oldRows).allSatisfy { $0.id == $1.id }
    }

    private func applyInPlace(
        _ newRows: Rows,
        morphing: Bool,
        wasAtBottom: Bool,
        change: ChatFeedUpdate.RowChange
    ) {
        let oldHeights = visibleRowHeights()
        rows = newRows
        updateFeed(newRows, change: change)
        if !morphing, insertDepth == 0, !isScrolling, hasVisibleHeightChange(from: oldHeights) {
            animateHeightChange()
            return
        }
        guard morphing, insertDepth == 0, !isScrolling else {
            if morphing {
                // A scroll or an insert is in flight: animating the transform without the row
                // height reads as a snap at the end, so the whole morph waits for it to settle.
                typingMorph.wait()
                refreshVisibleCells(invalidate: false)
                return
            }
            // A pending message is confirmed while its insert is still animating: re-laying out now
            // would snap the shift, so only the cells are refreshed.
            let invalidate = insertDepth == 0 && (change.structureChanged || change.updates?.isEmpty == false)
            refreshVisibleCells(invalidate: invalidate)
            return
        }
        typingMorph.startAnimating()
        refreshVisibleCells(invalidate: false)
        // One frame so the new row height and the message's metrics are measured before the
        // transform starts; starting both in the same pass let the layout race the morph.
        animateTypingMorph(wasAtBottom: wasAtBottom)
    }

    func updateFeed(_ rows: Rows, change: ChatFeedUpdate.RowChange) {
        sticky.invalidateCache()
        let width = collectionView.bounds.width
        if let updates = change.updates {
            feed.update(rows: rows, width: width, changed: updates, removed: change.removed)
        } else {
            feed.rebuild(rows: rows, width: width)
        }
    }

    func refreshVisibleCells(invalidate: Bool = true) {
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
