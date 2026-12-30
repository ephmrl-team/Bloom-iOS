//
//  ChatMessageCollectionController+Diff.swift
//  Bloom
//

import BloomCore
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

    /// A single row that disappeared, either the typing placeholder or a deleted message.
    func typingRemovalIndex(
        old: Rows,
        new: Rows,
        change _: ChatFeedUpdate.RowChange
    ) -> Int? {
        guard old.count == new.count + 1 else { return nil }
        let oldIDs = old.map(\.id)
        let newIDs = new.map(\.id)
        var removed = newIDs.count
        for index in 0 ..< newIDs.count where oldIDs[index] != newIDs[index] {
            removed = index
            break
        }
        guard removed < oldIDs.count else { return nil }
        var remaining = oldIDs
        remaining.remove(at: removed)
        return remaining == newIDs ? removed : nil
    }

    func beginTypingRemoval(
        _ newRows: Rows,
        at index: Int,
        change: ChatFeedUpdate.RowChange
    ) {
        let pending = ChatTypingRemoval.Pending(
            rows: newRows,
            index: index,
            removedID: row(at: index).id,
            change: change
        )
        switch typingRemoval {
        case .fading:
            typingRemoval = .fading(pending)
            return
        case .removing:
            typingRemoval = .removing(pending)
            return
        case .idle:
            break
        }
        let commit: @MainActor () -> Void = { [weak self] in self?.commitTypingRemoval() }
        if let cell = collectionView.cellForItem(at: IndexPath(item: index, section: 0)) as? ChatMessageCell {
            typingRemoval = .fading(pending)
            cell.fadeOut(completion: commit)
        } else {
            typingRemoval = .removing(pending)
            commit()
        }
    }

    func commitTypingRemoval() {
        let pending = typingRemoval.pending
        typingRemoval = .idle
        guard let pending else { return }
        let change = typingRemovalChange(for: pending)
        let anchor = firstVisibleIndex().flatMap {
            pending.index < $0 ? makeAnchor(oldIndex: $0, newIndex: $0 - 1) : nil
        }
        let updates = {
            self.rows = pending.rows
            self.updateFeed(pending.rows, change: change)
            self.collectionView.deleteItems(at: [IndexPath(item: pending.index, section: 0)])
        }
        collectionView.performBatchUpdates(updates) { [weak self] _ in
            self?.finishTypingRemoval(anchor: anchor)
        }
    }

    private func finishTypingRemoval(anchor: ChatFlowLayout.InsertAnchor?) {
        if let anchor {
            restoreAnchor(anchor)
        }
        refreshVisibleCells(invalidate: false)
        updateStickyDay()
        onScrollDistance?(max(0, collectionView.contentOffset.y + collectionView.contentInset.top))
        if collectionView.contentSize.height <= collectionView.bounds.height {
            loadOlderIfNeeded()
        }
    }

    private func typingRemovalChange(for pending: ChatTypingRemoval.Pending) -> ChatFeedUpdate.RowChange {
        var removed = pending.change.removed
        if let removedID = pending.removedID, !removed.contains(removedID) {
            removed.append(removedID)
        }
        return ChatFeedUpdate.RowChange(
            revision: pending.change.revision,
            updates: pending.change.updates,
            removed: removed,
            structureChanged: pending.change.structureChanged,
            typingMorph: pending.change.typingMorph
        )
    }

    func insert(
        _ newRows: Rows,
        at inserted: [IndexPath],
        change: ChatFeedUpdate.RowChange,
        wasAtBottom: Bool
    ) {
        insertDepth += 1
        let scrollsToBottom = insertsOwnPendingMessage(newRows, old: rows)
        let anchor = wasAtBottom ? nil : firstVisibleIndex()
        let compensates = anchor.map { (inserted.first?.item ?? 0) <= $0 } ?? false
        let insertAnchor = compensates
            ? anchor.map { makeAnchor(oldIndex: $0, newIndex: $0 + inserted.count) }
            : nil
        let updates = {
            self.rows = newRows
            self.updateFeed(newRows, change: change)
            self.collectionView.insertItems(at: inserted)
        }
        let completion: (Bool) -> Void = { [weak self] _ in
            self?.finishInsertBatch(anchor: insertAnchor, scrollsToBottom: scrollsToBottom)
        }
        let perform = { self.collectionView.performBatchUpdates(updates, completion: completion) }
        // Offscreen inserts while stationary must not animate or kill scroll deceleration; the
        // layout anchor handles the offset, and only a live scroll needs the animated transaction.
        if insertAnchor != nil, !isScrolling {
            UIView.performWithoutAnimation(perform)
        } else {
            perform()
        }
    }

    private func finishInsertBatch(anchor: ChatFlowLayout.InsertAnchor?, scrollsToBottom: Bool) {
        if let anchor {
            restoreAnchor(anchor)
        }
        finishInsert(scrollsToBottom: scrollsToBottom)
    }

    private func finishInsert(scrollsToBottom: Bool) {
        insertDepth -= 1
        if !hasPositioned {
            collectionView.setContentOffset(
                CGPoint(x: 0, y: -collectionView.contentInset.top),
                animated: false
            )
            hasPositioned = true
        }
        if scrollsToBottom {
            scrollToBottom()
            if !bottomScroll.isAnimating {
                onScrollDistance?(0)
            }
        } else {
            onScrollDistance?(max(0, collectionView.contentOffset.y + collectionView.contentInset.top))
        }
        // Grouping and the read receipt move between rows on every insert. No invalidation:
        // the batch already asked for the new sizes, and invalidating mid-scroll stops it.
        refreshVisibleCells(invalidate: false)
        startPendingMorphIfPossible()
    }

    func reload(_ newRows: Rows, change: ChatFeedUpdate.RowChange, scrollsToBottom: Bool = false) {
        rows = newRows
        updateFeed(newRows, change: change)
        reloadPreservingPosition()
        if scrollsToBottom {
            scrollToBottom()
            if !bottomScroll.isAnimating {
                onScrollDistance?(0)
            }
        }
    }

    func insertsOwnPendingMessage(_ newRows: Rows, old oldRows: Rows) -> Bool {
        for index in 0 ..< min(2, newRows.count) {
            let row = newRows[newRows.index(newRows.startIndex, offsetBy: index)]
            guard case let .message(item, _, _) = row, item.me, item.id < 0 else { continue }
            if !oldRows.prefix(3).contains(where: { $0.id == row.id }) {
                return true
            }
        }
        return false
    }

    func firstVisibleIndex() -> Int? {
        collectionView.indexPathsForVisibleItems
            .filter { $0.item < rows.count }
            .map(\.item)
            .min()
    }

    private func prefixHeight(upTo index: Int) -> CGFloat {
        let width = collectionView.bounds.width
        guard width > 0, index > 0 else { return 0 }
        var total: CGFloat = 0
        for item in 0 ..< min(index, rows.count) {
            total += feed.height(for: row(at: item), width: width)
        }
        return total
    }

    private func makeAnchor(oldIndex: Int, newIndex: Int) -> ChatFlowLayout.InsertAnchor {
        let oldOffset = collectionView.contentOffset.y
        let oldPrefix = prefixHeight(upTo: oldIndex)
        let oldMinY = collectionView.layoutAttributesForItem(
            at: IndexPath(item: oldIndex, section: 0)
        )?.frame.minY ?? oldPrefix
        let token = flowLayout.preserveAnchor(
            at: IndexPath(item: newIndex, section: 0),
            distanceFromOffset: oldMinY - oldOffset
        )
        return .init(index: newIndex, oldOffset: oldOffset, oldMinY: oldMinY, token: token)
    }

    private func restoreAnchor(_ anchor: ChatFlowLayout.InsertAnchor) {
        flowLayout.clearPreservedAnchor(anchor.token)
        guard !isScrolling else { return }
        let newMinY = collectionView.layoutAttributesForItem(
            at: IndexPath(item: anchor.index, section: 0)
        )?.frame.minY ?? prefixHeight(upTo: anchor.index)
        let desired = anchor.oldOffset + newMinY - anchor.oldMinY
        if abs(collectionView.contentOffset.y - desired) > 0.5 {
            collectionView.setContentOffset(CGPoint(x: 0, y: desired), animated: false)
        }
    }
}
