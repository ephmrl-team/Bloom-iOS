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
    let stickyDay = ChatDayPillView()

    typealias Rows = ReversedCollection<[MessageRow]>

    var hasMore = false
    var rows: Rows = [MessageRow]().reversed()
    var feed = ChatFeedMetrics()
    let flight = ChatScrollFlight()
    var seenID = 0
    var lastOwnID = 0
    var lastReadOwnID = 0
    var appearing: Set<UUID> = []
    var lifted: UUID?
    /// Window frames of the bubbles already on screen when a thread opens; they fly from there.
    var transferSources: [Int: CGRect] = [:]
    var enteredMessages: Set<UUID> = []
    /// Bubbles whose twin is flying into the thread: the row behind stays empty.
    var hiddenMessages: Set<Int> = []
    var returnSources: [Int: CGRect] = [:]
    /// Only the thread list animates its bubbles in.
    var animatesEntrance = false
    struct PendingTypingRemoval {
        let rows: Rows
        let seenID: Int
        let index: Int
    }

    var pendingTypingRemoval: PendingTypingRemoval?
    var isRemovingTyping = false
    var expandedStatus: Set<UUID> = []
    var accent: AppAccent = .blue
    private var statusTask: Task<Void, Never>?
    var stickyHideTask: Task<Void, Never>?
    var isStickyVisible = false
    var stickyTitle: String?
    private var isLoadingOlder = false
    var topInset: CGFloat = 0
    private var composerHeight: CGFloat = 0
    /// The composer's exact height above the screen edge: footer, its paddings and the keyboard.
    private var bottomInset: CGFloat {
        let keyboardHeight = keyboard?.visibleHeight ?? 0
        return composerHeight
            + Theme.spacing.md
            + KeyboardTracker.bottomInset(for: keyboardHeight > 0 ? 1 : 0)
            + keyboardHeight
    }

    var hasPositioned = false
    /// Insert animations in flight; re-laying out during one snaps the shift.
    var insertDepth = 0
    var needsRelayout = false
    /// A typing morph is animating: updates are coalesced so a second layout pass cannot snap it.
    var isMorphingTyping = false
    var pendingMorphUpdate: PendingMorphUpdate?
    /// The morph waited for a scroll or an insert to settle.
    var pendingMorphStart = false

    var onLoadOlder: (() -> Void)?
    var onDidShow: ((UUID) -> Void)?
    var onDelete: ((MessageItem) -> Void)?
    var onReply: ((MessageItem) -> Void)?
    var onOpenThread: ((Int) -> Void)?
    /// Threads draw peer bubbles as liquid glass; the main feed keeps the plain fill.
    var glassIncoming = false
    /// Thread mode: bare bubbles, no quote above and no reply count below.
    var hidesReplyChrome = false {
        didSet { feed.showsReplyChrome = !hidesReplyChrome }
    }

    /// A thread is open on top: its own list owns the keyboard, so the feed underneath stays put.
    var ignoresKeyboard = false

    weak var keyboard: KeyboardTracker? {
        didSet {
            guard keyboard !== oldValue else { return }
            keyboard?.observeKeyboard(self) { [weak self] in self?.applyInsets(animated: true) }
        }
    }

    weak var contextMenu: ChatContextMenuModel?

    override func loadView() {
        let container = UIView()
        container.backgroundColor = .clear
        view = container
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        installViews()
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
        flight.attach(collectionView)
        flight.onStop = { [weak self] in self?.finishScrolling() }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        flight.cancel()
        stickyHideTask?.cancel()
        stickyHideTask = nil
        isStickyVisible = false
        stickyDay.hide(animated: false)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        collectionView.frame = view.bounds
        let width = collectionView.bounds.width
        if width > 0, width != feed.width {
            feed.rebuild(rows: rows, width: width)
            reloadPreservingPosition()
        }
        updateStickyDay()
    }

    func update(_ update: ChatFeedUpdate) {
        hasMore = update.hasMore
        isLoadingOlder = update.isLoadingOlder
        topInset = update.topInset
        composerHeight = update.composerHeight
        applyInsets(animated: false)
        updateLifted(update.lifted)
        returnSources = update.returnSources
        applyHiddenMessages(update.hiddenMessages)
        let accentChanged = update.accent != accent
        accent = update.accent
        apply(
            rows: update.rows,
            appearing: update.appearing,
            seenID: update.seenID,
            force: accentChanged
        )
    }

    // MARK: - Insets and lift

    func presentMenu(item: MessageItem, anchor: CGRect) {
        guard anchor.width > 0, anchor.height > 0 else { return }
        flight.cancel()
        // The menu bubble must wrap exactly like the row, so its size comes from the same metrics.
        let metrics = ChatBubbleLayout.metrics(for: item, width: collectionView.bounds.width)
        let rect = CGRect(origin: anchor.origin, size: metrics.size)
        let frame = collectionView.convert(collectionView.bounds, to: nil)
        keyboard?.suspendForContextMenu(viewportBottom: frame.maxY - collectionView.contentInset.top)
        var actions = ChatMenuActions()
        actions.copy = { UIPasteboard.general.string = item.content }
        if let onReply {
            actions.reply = { onReply(item) }
        }
        // Delete is paused for now.
        // if item.me {
        //     // shortcut: the backend has no delete endpoint, so the row is dropped locally only.
        //     actions.delete = { [weak self] in self?.onDelete?(item) }
        // }
        contextMenu?.present(item: item, anchor: rect, actions: actions)
    }

    func loadOlderIfNeeded() {
        guard hasMore, !isLoadingOlder, !rows.isEmpty else { return }
        onLoadOlder?()
    }

    func row(at index: Int) -> MessageRow {
        rows[rows.index(rows.startIndex, offsetBy: index)]
    }

    /// The read receipt expands in place; the state lives here so cell reuse cannot reset it.
    func toggleStatus(_ renderID: UUID) {
        statusTask?.cancel()
        let expand = !expandedStatus.contains(renderID)
        expandedStatus = expand ? [renderID] : []
        messageCell(for: renderID)?.setStatusExpanded(expand, animated: true)
        guard expand else { return }
        statusTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(2500))
            guard !Task.isCancelled else { return }
            self?.expandedStatus = []
            self?.messageCell(for: renderID)?.setStatusExpanded(false, animated: true)
        }
    }

    private func messageCell(for renderID: UUID) -> ChatMessageCell? {
        collectionView.visibleCells
            .compactMap { $0 as? ChatMessageCell }
            .first { $0.renderID == renderID }
    }
}

private extension ChatMessageCollectionController {
    /// Keeps the last message on the composer's edge: the keyboard moves the inset and the offset
    /// together, and the menu hands the keyboard's room to the content instead.
    /// `animated` is true only for a keyboard frame; a growing composer is tracked per frame.
    func applyInsets(animated: Bool) {
        guard !ignoresKeyboard else { return }
        let hold = keyboard?.frozenPadding(viewportBottom: viewportBottom - bottomInset) ?? 0
        let inset = UIEdgeInsets(top: bottomInset + hold, left: 0, bottom: topInset, right: 0)
        guard collectionView.contentInset != inset else { return }
        let oldTop = collectionView.contentInset.top
        let atBottom = !hasPositioned || collectionView.contentOffset.y <= -oldTop + 4
        collectionView.contentInset = inset
        collectionView.scrollIndicatorInsets = inset
        guard hasPositioned, atBottom else { return }
        let target = CGPoint(x: 0, y: -inset.top)
        if animated, let keyboard {
            // Same duration and curve as the keyboard, so the last message stays on its edge.
            keyboard.animateWithKeyboard { [weak self] in
                self?.collectionView.contentOffset = target
            }
        } else if collectionView.isTracking || collectionView.isDecelerating {
            collectionView.contentOffset = target
        } else {
            // A growing composer changes the inset in one layout pass; move the last message with
            // the same 0.2 s the composer's height animates over instead of jumping.
            UIView.animate(withDuration: 0.2, delay: 0, options: [.beginFromCurrentState, .curveEaseInOut]) {
                self.collectionView.contentOffset = target
            }
        }
    }
}
