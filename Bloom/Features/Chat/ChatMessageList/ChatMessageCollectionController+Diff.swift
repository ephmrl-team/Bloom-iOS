//
//  ChatMessageCollectionController+Diff.swift
//  Bloom
//

import UIKit

extension ChatMessageCollectionController {
    /// The peer's typing bubble became their message: same row id, only the content changed.
    func isTypingMorph(old: Rows, new: Rows, change: ChatFeedUpdate.RowChange) -> Bool {
        if change.updates != nil {
            return change.typingMorph
        }
        for (oldRow, newRow) in zip(old, new) where oldRow.id == newRow.id {
            guard case let .message(oldItem, _, _) = oldRow,
                  case let .message(newItem, _, _) = newRow
            else { continue }
            if oldItem.isTyping, !newItem.isTyping {
                return true
            }
        }
        return false
    }

    /// The typing row is the only one that disappears without a message taking its place.
    func typingRemovalIndex(
        old: Rows,
        new: Rows,
        change: ChatFeedUpdate.RowChange
    ) -> Int? {
        guard old.count == new.count + 1 else { return nil }
        if change.updates != nil, change.removed.count == 1,
           let first = old.first, first.id == change.removed[0],
           case let .message(item, _, _) = first, item.isTyping
        {
            return 0
        }
        guard let index = old.firstIndex(where: {
            if case let .message(item, _, _) = $0 {
                return item.isTyping
            }
            return false
        })
        else { return nil }
        let offset = old.distance(from: old.startIndex, to: index)
        let oldIDs = old.enumerated().compactMap { $0.offset == offset ? nil : $0.element.id }
        guard oldIDs == new.map(\.id) else { return nil }
        return offset
    }

    func beginTypingRemoval(
        _ newRows: Rows,
        at index: Int,
        change: ChatFeedUpdate.RowChange
    ) {
        pendingTypingRemoval = PendingTypingRemoval(
            rows: newRows,
            index: index,
            removedID: row(at: index).id,
            change: change
        )
        guard !isRemovingTyping else { return }
        isRemovingTyping = true
        let commit: @MainActor () -> Void = { [weak self] in self?.commitTypingRemoval() }
        if let cell = collectionView.cellForItem(at: IndexPath(item: index, section: 0)) as? ChatMessageCell {
            cell.fadeOut(completion: commit)
        } else {
            commit()
        }
    }

    func commitTypingRemoval() {
        isRemovingTyping = false
        guard let pending = pendingTypingRemoval else { return }
        pendingTypingRemoval = nil
        let change = ChatFeedUpdate.RowChange(
            revision: pending.change.revision,
            updates: pending.change.updates,
            removed: typingRemovalIDs(for: pending),
            structureChanged: pending.change.structureChanged,
            typingMorph: pending.change.typingMorph
        )
        let updates = {
            self.rows = pending.rows
            self.updateFeed(pending.rows, change: change)
            self.collectionView.deleteItems(at: [IndexPath(item: pending.index, section: 0)])
        }
        collectionView.performBatchUpdates(updates) { [weak self] _ in
            guard let self else { return }
            self.refreshVisibleCells(invalidate: false)
            self.updateStickyDay()
            if self.collectionView.contentSize.height <= self.collectionView.bounds.height {
                self.loadOlderIfNeeded()
            }
        }
    }

    private func typingRemovalIDs(for pending: PendingTypingRemoval) -> [MessageRow.RowID] {
        var removed = pending.change.removed
        if let removedID = pending.removedID, !removed.contains(removedID) {
            removed.append(removedID)
        }
        return removed
    }

    func insert(
        _ newRows: Rows,
        at inserted: [IndexPath],
        change: ChatFeedUpdate.RowChange
    ) {
        insertDepth += 1
        let updates = {
            self.rows = newRows
            self.updateFeed(newRows, change: change)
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
            self.startPendingMorphIfPossible()
        }
        // No `performWithoutAnimation`: it disables Core Animation actions for the whole transaction
        // and kills the scroll's deceleration at the load point.
        collectionView.performBatchUpdates(updates, completion: finish)
    }

    func reload(_ newRows: Rows, change: ChatFeedUpdate.RowChange) {
        rows = newRows
        updateFeed(newRows, change: change)
        reloadPreservingPosition()
    }
}
