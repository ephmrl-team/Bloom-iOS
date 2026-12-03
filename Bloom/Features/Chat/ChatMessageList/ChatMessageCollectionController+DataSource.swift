//
//  ChatMessageCollectionController+DataSource.swift
//  Bloom
//

import UIKit

// MARK: - Insertion

extension ChatMessageCollectionController {
    /// Older rows are appended at the far end, so the offset does not move and the scroll keeps its
    /// inertia. New messages are inserted at index 0 only while the list sits at the bottom.
    func insertionIndexes(
        old: [MessageRow],
        new: [MessageRow],
        wasAtBottom: Bool
    ) -> [IndexPath]? {
        guard new.count > old.count else { return nil }
        // Compare ids, not rows: the boundary row changes its grouping flags on every page.
        if new.prefix(old.count).map(\.id) == old.map(\.id) {
            return (old.count ..< new.count).map { IndexPath(item: $0, section: 0) }
        }
        if wasAtBottom, new.suffix(old.count).map(\.id) == old.map(\.id) {
            return (0 ..< (new.count - old.count)).map { IndexPath(item: $0, section: 0) }
        }
        return nil
    }
}

// MARK: - UICollectionViewDataSource

extension ChatMessageCollectionController: UICollectionViewDataSource {
    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        rows.count
    }

    func collectionView(
        _ collectionView: UICollectionView,
        cellForItemAt indexPath: IndexPath
    ) -> UICollectionViewCell {
        let row = rows[indexPath.item]
        let identifier: String
        switch row {
        case .day: identifier = ChatDayCell.reuseID
        case .message: identifier = ChatMessageCell.reuseID
        }
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: identifier, for: indexPath)
        configure(cell, row: row)
        return cell
    }

    func configure(_ cell: UICollectionViewCell, row: MessageRow) {
        let width = collectionView.bounds.width
        switch (cell, row) {
        case let (cell as ChatDayCell, .day(_, title)):
            cell.configure(title: title, width: width, height: feed.baseHeight(for: row, width: width))
        case let (cell as ChatMessageCell, .message(item, isGroupStart, isGroupEnd)):
            let metrics = feed.bubble(for: row, width: width)
                ?? ChatBubbleLayout.metrics(for: item, width: width)
            cell.configure(
                row: .message(item: item, isGroupStart: isGroupStart, isGroupEnd: isGroupEnd),
                metrics: metrics,
                state: ChatCellState(
                    seenID: seenID,
                    isLifted: lifted == item.renderID,
                    accent: accent,
                    width: width
                ),
                onLongPress: { [weak self] item, anchor in
                    self?.presentMenu(item: item, anchor: anchor)
                }
            )
        default:
            break
        }
    }
}

// MARK: - UICollectionViewDelegateFlowLayout

extension ChatMessageCollectionController: UICollectionViewDelegateFlowLayout {
    func collectionView(
        _ collectionView: UICollectionView,
        layout collectionViewLayout: UICollectionViewLayout,
        sizeForItemAt indexPath: IndexPath
    ) -> CGSize {
        let row = rows[indexPath.item]
        let height = feed.height(for: row, seenID: seenID, width: collectionView.bounds.width)
        return CGSize(width: collectionView.bounds.width, height: height)
    }

    func collectionView(
        _ collectionView: UICollectionView,
        willDisplay cell: UICollectionViewCell,
        forItemAt indexPath: IndexPath
    ) {
        guard indexPath.item < rows.count else { return }
        if indexPath.item >= rows.count - 4 {
            loadOlderIfNeeded()
        }
        guard case let .message(item, _, _) = rows[indexPath.item],
              appearing.contains(item.renderID),
              let cell = cell as? ChatMessageCell
        else { return }
        cell.animateAppearance { [weak self] in
            self?.onDidShow?(item.renderID)
        }
    }

    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        keyboard?.dismiss()
    }
}
