//
//  ChatMessageCollectionController.swift
//  Bloom
//

import UIKit

/// The chat feed: an inverted collection view, so index 0 is the newest message at the bottom and an
/// older page appended to the data never moves `contentOffset`.
final class ChatMessageCollectionController: UIViewController {
    private let flowLayout = UICollectionViewFlowLayout()
    private(set) lazy var collectionView = UICollectionView(frame: .zero, collectionViewLayout: flowLayout)

    var rows: [MessageRow] = []
    var feed = ChatFeedMetrics()
    var seenID = 0
    var appearing: Set<UUID> = []
    var lifted: UUID?
    var accent: AppAccent = .blue
    private var hasMore = false
    private var isLoadingOlder = false
    private var topInset: CGFloat = 0
    private var bottomInset: CGFloat = 0
    private var hasPositioned = false
    /// Insert animations in flight; re-laying out during one snaps the shift.
    private var insertDepth = 0

    var onLoadOlder: (() -> Void)?
    var onDidShow: ((UUID) -> Void)?
    var onDelete: ((MessageItem) -> Void)?
    weak var keyboard: KeyboardTracker?
    weak var contextMenu: ChatContextMenuModel?

    override func loadView() {
        view = collectionView
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        flowLayout.scrollDirection = .vertical
        flowLayout.minimumLineSpacing = 0
        flowLayout.minimumInteritemSpacing = 0
        flowLayout.estimatedItemSize = .zero
        flowLayout.sectionInset = .zero
        collectionView.backgroundColor = .clear
        collectionView.topEdgeEffect.isHidden = true
        collectionView.bottomEdgeEffect.isHidden = true
        collectionView.leftEdgeEffect.isHidden = true
        collectionView.rightEdgeEffect.isHidden = true
        collectionView.contentInsetAdjustmentBehavior = .never
        collectionView.showsVerticalScrollIndicator = false
        collectionView.alwaysBounceVertical = true
        collectionView.transform = CGAffineTransform(scaleX: 1, y: -1)
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.register(ChatMessageCell.self, forCellWithReuseIdentifier: ChatMessageCell.reuseID)
        collectionView.register(ChatDayCell.self, forCellWithReuseIdentifier: ChatDayCell.reuseID)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let width = collectionView.bounds.width
        guard width > 0, width != feed.width else { return }
        feed.rebuild(rows: rows, width: width)
        reloadPreservingPosition()
    }

    func update(_ update: ChatFeedUpdate) {
        hasMore = update.hasMore
        isLoadingOlder = update.isLoadingOlder
        topInset = update.topInset
        bottomInset = update.bottomInset
        applyInsets()
        updateLifted(update.lifted)
        let accentChanged = update.accent != accent
        accent = update.accent
        apply(
            rows: Array(update.rows.reversed()),
            appearing: update.appearing,
            seenID: update.seenID,
            force: accentChanged
        )
    }

    // MARK: - Data

    func apply(
        rows newRows: [MessageRow],
        appearing newAppearing: Set<UUID>,
        seenID newSeenID: Int,
        force: Bool
    ) {
        appearing = newAppearing
        guard force || newSeenID != seenID || newRows != rows else { return }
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
            // Older pages arrive at the far end: animating them is invisible and stops the scroll.
            insert(newRows, seenID: newSeenID, at: inserted, animated: inserted.first?.item == 0)
        } else {
            reload(newRows, seenID: newSeenID)
        }
        if collectionView.contentSize.height <= collectionView.bounds.height {
            loadOlderIfNeeded()
        }
    }

    private func applyInPlace(_ newRows: [MessageRow], seenID newSeenID: Int) {
        seenID = newSeenID
        rows = newRows
        feed.rebuild(rows: newRows, width: collectionView.bounds.width)
        // A pending message is confirmed while its insert is still animating: re-laying out now
        // would snap the shift, so only the cells are refreshed.
        refreshVisibleCells(invalidate: insertDepth == 0)
    }

    private func insert(
        _ newRows: [MessageRow],
        seenID newSeenID: Int,
        at inserted: [IndexPath],
        animated: Bool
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
        if animated {
            collectionView.performBatchUpdates(updates, completion: finish)
        } else {
            UIView.performWithoutAnimation {
                collectionView.performBatchUpdates(updates, completion: finish)
            }
        }
    }

    private func reload(_ newRows: [MessageRow], seenID newSeenID: Int) {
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
            configure(cell, row: rows[indexPath.item])
        }
        if invalidate {
            collectionView.collectionViewLayout.invalidateLayout()
        }
    }

    private func reloadPreservingPosition() {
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
    }

    // MARK: - Insets and lift

    private func updateLifted(_ id: UUID?) {
        guard id != lifted else { return }
        lifted = id
        for case let cell as ChatMessageCell in collectionView.visibleCells {
            cell.setLifted(cell.renderID == id)
        }
    }

    func presentMenu(item: MessageItem, anchor: CGRect) {
        guard anchor.width > 0, anchor.height > 0 else { return }
        // The menu bubble must wrap exactly like the row, so its size comes from the same metrics.
        let metrics = ChatBubbleLayout.metrics(for: item, width: collectionView.bounds.width)
        let rect = CGRect(origin: anchor.origin, size: metrics.size)
        let frame = collectionView.convert(collectionView.bounds, to: nil)
        keyboard?.suspendForContextMenu(viewportBottom: frame.maxY - collectionView.contentInset.top)
        var actions = ChatMenuActions()
        actions.copy = { UIPasteboard.general.string = item.content }
        if item.me {
            // shortcut: the backend has no delete endpoint, so the row is dropped locally only.
            actions.delete = { [weak self] in self?.onDelete?(item) }
        }
        contextMenu?.present(item: item, anchor: rect, actions: actions)
    }

    func loadOlderIfNeeded() {
        guard hasMore, !isLoadingOlder, !rows.isEmpty else { return }
        onLoadOlder?()
    }
}

private extension ChatMessageCollectionController {
    /// Keeps the last message on the composer's edge: the keyboard moves the inset and the offset
    /// together, and the menu hands the keyboard's room to the content instead.
    func applyInsets() {
        let frame = collectionView.convert(collectionView.bounds, to: nil)
        let hold = keyboard?.frozenPadding(viewportBottom: frame.maxY - bottomInset) ?? 0
        let inset = UIEdgeInsets(top: bottomInset + hold, left: 0, bottom: topInset, right: 0)
        guard collectionView.contentInset != inset else { return }
        let oldTop = collectionView.contentInset.top
        let atBottom = !hasPositioned || collectionView.contentOffset.y <= -oldTop + 4
        collectionView.contentInset = inset
        collectionView.scrollIndicatorInsets = inset
        guard hasPositioned, atBottom else { return }
        let target = CGPoint(x: 0, y: -inset.top)
        if let keyboard {
            // Same duration and curve as the keyboard, so the last message stays on its edge.
            keyboard.animateWithKeyboard { [weak self] in
                self?.collectionView.contentOffset = target
            }
        } else {
            collectionView.setContentOffset(target, animated: false)
        }
    }
}
