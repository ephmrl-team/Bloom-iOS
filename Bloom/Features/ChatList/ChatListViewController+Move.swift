//
//  ChatListViewController+Move.swift
//  Bloom
//

import UIKit

extension ChatListViewController {
    func visibleRowRects(for rows: [ChatListRowModel]) -> [Int: CGRect] {
        var rects: [Int: CGRect] = [:]
        for indexPath in tableView.indexPathsForVisibleRows ?? []
            where rows.indices.contains(indexPath.row)
        {
            rects[rows[indexPath.row].chatID] = tableView.rectForRow(at: indexPath)
        }
        return rects
    }

    func applyMove(
        from oldIndex: Int,
        to newIndex: Int,
        oldRects: [Int: CGRect],
        snapshot: ChatListSnapshot
    ) {
        let movedID = rows.indices.contains(newIndex) ? rows[newIndex].chatID : nil
        let targetBackground = prepareBackgroundForMove()
        tableView.reloadData()
        tableView.layoutIfNeeded()
        let cells = prepareMoveCells(oldRects: oldRects, movedID: movedID)
        isAnimatingMove = true
        animateMove(cells: cells, targetBackground: targetBackground, snapshot: snapshot)
    }

    private func prepareBackgroundForMove() -> CGRect? {
        let target = pinnedBackgroundFrame(offset: tableView.contentOffset.y)
        if pinnedBackgroundView.isHidden {
            pinnedBackgroundView.frame = CGRect(
                x: 0,
                y: 0,
                width: tableView.bounds.width,
                height: topInset
            )
            pinnedBackgroundView.isHidden = false
        }
        return target
    }

    private func prepareMoveCells(oldRects: [Int: CGRect], movedID: Int?) -> [ChatListCell] {
        var animated: [ChatListCell] = []
        for indexPath in tableView.indexPathsForVisibleRows ?? [] {
            guard let cell = tableView.cellForRow(at: indexPath) as? ChatListCell,
                  let model = row(at: indexPath)
            else { continue }
            let newRect = tableView.rectForRow(at: indexPath)
            if let oldRect = oldRects[model.chatID] {
                let delta = oldRect.minY - newRect.minY
                guard abs(delta) > 0.5 else { continue }
                cell.transform = CGAffineTransform(translationX: 0, y: delta)
                if model.chatID == movedID {
                    cell.layer.zPosition = 1
                }
                animated.append(cell)
            } else if model.chatID == movedID {
                cell.alpha = 0
                animated.append(cell)
            }
        }
        return animated
    }

    private func animateMove(
        cells: [ChatListCell],
        targetBackground: CGRect?,
        snapshot: ChatListSnapshot
    ) {
        UIView.animate(
            withDuration: 0.52,
            delay: 0,
            usingSpringWithDamping: 0.78,
            initialSpringVelocity: 0.15,
            options: [.allowUserInteraction, .beginFromCurrentState]
        ) {
            for cell in cells {
                cell.transform = .identity
                cell.alpha = 1
            }
            if let targetBackground {
                self.pinnedBackgroundView.frame = targetBackground
            }
        } completion: { [weak self] _ in
            self?.finishMove(cells: cells, targetBackground: targetBackground, snapshot: snapshot)
        }
    }

    private func finishMove(
        cells: [ChatListCell],
        targetBackground: CGRect?,
        snapshot: ChatListSnapshot
    ) {
        isAnimatingMove = false
        for cell in cells {
            cell.layer.zPosition = 0
        }
        if let targetBackground {
            pinnedBackgroundView.frame = targetBackground
        }
        guard self.snapshot == snapshot else { return }
        reconfigureVisibleCells(snapshot: snapshot)
        updateOverlay()
    }
}
