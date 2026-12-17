//
//  ChatMessageCollectionController+StickyDay.swift
//  Bloom
//

import UIKit

extension ChatMessageCollectionController {
    func installViews() {
        collectionView.frame = view.bounds
        collectionView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(collectionView)
        stickyDay.isHidden = true
        stickyDay.isUserInteractionEnabled = false
        stickyTitle = nil
        stickyDayID = nil
        occludedDayID = nil
        view.addSubview(stickyDay)
        installReplySwipe()
    }

    /// Pins the day of the topmost visible message, like Telegram's floating date. It appears
    /// only while the feed scrolls and fades back out three seconds after the scroll settles.
    func updateStickyDay() {
        guard !rows.isEmpty else {
            stickyTitle = nil
            stickyDayID = nil
            hideStickyDay(animated: isStickyVisible)
            return
        }
        // Probe the content under the sticky pill, not the viewport top: the title must change
        // when the next date separator reaches the pinned pill, not when it first peeks under
        // the navigation bar.
        let probeY = topInset + Theme.spacing.sm + ChatDayPillView.height / 2
        let probe = collectionView.convert(CGPoint(x: view.bounds.midX, y: probeY), from: view)
        let top = collectionView.indexPathForItem(at: probe)?.item
            ?? collectionView.indexPathsForVisibleItems.max(by: { $0.item < $1.item })?.item
        guard let top, top < rows.count, let day = stickyDay(from: top) else {
            stickyTitle = nil
            stickyDayID = nil
            hideStickyDay(animated: isStickyVisible)
            return
        }
        stickyDayID = day.id
        setStickyTitle(day.title, animated: isStickyVisible)
        updateInlineDayOcclusion(animated: isStickyVisible)
    }

    /// Cancels a pending hide and brings the pill in when the feed starts moving.
    func showStickyDay() {
        guard stickyTitle != nil else { return }
        stickyHideTask?.cancel()
        guard !isStickyVisible else { return }
        isStickyVisible = true
        stickyDay.show(animated: true)
        updateInlineDayOcclusion(animated: true)
    }

    static func inlineOccludedDayID(
        stickyDayID: MessageRow.RowID?,
        isStickyVisible: Bool
    ) -> MessageRow.RowID? {
        isStickyVisible ? stickyDayID : nil
    }

    /// Hides the separator that duplicates the pinned date, with the same blur the pill uses.
    func updateInlineDayOcclusion(animated: Bool) {
        let target = Self.inlineOccludedDayID(
            stickyDayID: stickyDayID,
            isStickyVisible: isStickyVisible
        )
        guard target != occludedDayID else { return }
        occludedDayID = target
        for case let cell as ChatDayCell in collectionView.visibleCells {
            guard let indexPath = collectionView.indexPath(for: cell),
                  indexPath.item < rows.count
            else { continue }
            cell.setOccluded(row(at: indexPath.item).id == target, animated: animated)
        }
    }

    /// Starts the three-second timer that fades the pill out once scrolling has stopped.
    func scheduleStickyHide() {
        stickyHideTask?.cancel()
        guard isStickyVisible else { return }
        stickyHideTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            self?.hideStickyDay(animated: true)
        }
    }
}

private extension ChatMessageCollectionController {
    func stickyDay(from index: Int) -> (id: MessageRow.RowID, title: String)? {
        for row in rows.dropFirst(index) {
            if case let .day(_, title) = row {
                return (row.id, title)
            }
        }
        return nil
    }

    func setStickyTitle(_ title: String, animated: Bool) {
        let width = stickyDay.configure(title: title, animated: animated && title != stickyTitle)
        stickyTitle = title
        let frame = CGRect(
            x: (view.bounds.width - width) / 2,
            y: topInset + Theme.spacing.sm,
            width: width,
            height: ChatDayPillView.height
        )
        guard stickyDay.frame != frame else { return }
        if animated {
            UIView.animate(withDuration: 0.32, delay: 0, options: [.beginFromCurrentState, .curveEaseInOut]) {
                self.stickyDay.frame = frame
            }
        } else {
            stickyDay.frame = frame
        }
    }

    func hideStickyDay(animated: Bool) {
        guard isStickyVisible else { return }
        isStickyVisible = false
        stickyDay.hide(animated: animated)
        updateInlineDayOcclusion(animated: animated)
    }
}
