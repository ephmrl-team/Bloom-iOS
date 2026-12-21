//
//  ChatListViewController+Deletion.swift
//  Bloom
//

import UIKit

extension ChatListViewController {
    func deletionIndex(from oldIDs: [Int], to newIDs: [Int]) -> Int? {
        guard newIDs.count == oldIDs.count - 1 else { return nil }
        for index in oldIDs.indices {
            var candidate = oldIDs
            candidate.remove(at: index)
            if candidate == newIDs {
                return index
            }
        }
        return nil
    }

    func applyDeletion(at index: Int, snapshot: ChatListSnapshot) {
        let target = pinnedBackgroundFrame(offset: tableView.contentOffset.y)
        pinnedBackgroundView.layer.removeAllAnimations()
        UIView.animate(
            withDuration: 0.3,
            delay: 0,
            options: [.curveEaseInOut, .allowUserInteraction, .beginFromCurrentState]
        ) {
            if let target {
                self.pinnedBackgroundView.frame = target
            }
        }
        tableView.performBatchUpdates {
            tableView.deleteRows(at: [IndexPath(row: index, section: 0)], with: .fade)
        } completion: { [weak self] _ in
            guard let self, self.snapshot == snapshot else { return }
            self.reconfigureVisibleCells(snapshot: snapshot)
            self.updateOverlay()
        }
    }
}
