//
//  ChatMessageCollectionController.swift
//  Bloom
//

import BloomCore
import UIKit

/// The chat feed: an inverted collection view, so index 0 is the newest message at the bottom and an
/// older page appended to the data never moves `contentOffset`.
final class ChatMessageCollectionController: UIViewController {
    let flowLayout = ChatFlowLayout()
    private(set) lazy var collectionView = UICollectionView(frame: .zero, collectionViewLayout: flowLayout)
    let stickyDay = ChatDayPillView()

    typealias Rows = ReversedCollection<[MessageRow]>

    var hasMore = false
    var rows: Rows = [MessageRow]().reversed()
    var feed = ChatFeedMetrics()
    let flight = ChatScrollFlight()
    let bottomScroll = ChatScrollBottomAnimator()
    var seenID = 0
    var appliedRowRevision = Int.min
    var lastOwnID = 0
    var lastReadOwnID = 0
    var appearing: Set<UUID> = []
    var unsentIDs: Set<Int> = []
    var lifted: UUID?
    /// Window frames of the bubbles already on screen when a thread opens; they fly from there.
    var transferSources: [Int: CGRect] = [:]
    var enteredMessages: Set<UUID> = []
    /// Bubbles whose twin is flying into the thread: the row behind stays empty.
    var hiddenMessages: Set<Int> = []
    var returnSources: [Int: CGRect] = [:]
    /// Only the thread list animates its bubbles in.
    var animatesEntrance = false
    var typingRemoval = ChatTypingRemoval.idle
    var expandedStatus: Set<UUID> = []
    var accent: AppAccent = .blue
    var clearGlass = false
    var uploadProgress: [String: Double] = [:]
    var peerIsRecording = false
    private var statusTask: Task<Void, Never>?
    var sticky = ChatStickyDayState()
    let replySwipeIndicator = ChatReplyIndicatorView()
    var replySwipeTriggered = false
    private var isLoadingOlder = false
    var topInset: CGFloat = 0
    private var composerHeight: CGFloat = 0
    /// The composer's exact height above the screen edge: footer, its paddings and the keyboard.
    var bottomInset: CGFloat {
        guard !previewMode else { return Theme.spacing.lg }
        let keyboardHeight = keyboard?.visibleHeight ?? 0
        return composerHeight
            + Theme.spacing.md
            + KeyboardTracker.bottomInset(for: keyboardHeight > 0 ? 1 : 0)
            + keyboardHeight
    }

    var hasPositioned = false
    /// The feed follows the composer and the keyboard while the reader stays on the newest
    /// message. Tracked from the drag, because the offset lags mid-animation during a resize.
    var isPinnedToBottom = true
    /// Insert animations in flight; re-laying out during one snaps the shift.
    var insertDepth = 0
    var needsRelayout = false
    var typingMorph = ChatTypingMorphState()
    var prefetchTasks: [IndexPath: (id: UUID, task: Task<Void, Never>)] = [:]
    weak var hookedStore: MessagesStore?

    var onLoadOlder: (() -> Void)?
    var onDidShow: ((UUID) -> Void)?
    var onDelete: ((MessageItem) -> Void)?
    var onForward: ((MessageItem) -> Void)?
    var onReply: ((MessageItem) -> Void)?
    var onOpenThread: ((Int) -> Void)?
    var onOpenLink: ((URL) -> Void)?
    var onOpenMention: ((String, UUID) -> Void)?
    var onResendUnsent: ((MessageItem) -> Void)?
    var onDeleteUnsent: ((MessageItem) -> Void)?
    var onDeleteMessage: ((MessageItem, Bool) -> Void)?
    var loadPreviewImage: (@MainActor (MediaAttachment) async -> UIImage?)?
    var loadVoiceURL: (@MainActor (MediaAttachment) async -> URL?)?
    let voicePlayer = ChatVoicePlayer()
    let voiceMiniPlayer = ChatVoiceMiniPlayerView()
    var onVoicePlayerVisibilityChanged: ((Bool) -> Void)?
    var isVoiceMiniPlayerVisible = false
    /// Distance from the newest message, in points, on every scroll frame.
    var onScrollDistance: ((CGFloat) -> Void)?
    /// Threads draw peer bubbles as liquid glass; the main feed keeps the plain fill.
    var glassIncoming = false
    /// Thread mode: bare bubbles, no quote above and no reply count below.
    var hidesReplyChrome = false {
        didSet { feed.showsReplyChrome = !hidesReplyChrome }
    }

    /// Context-menu preview: non-scrolling, no composer insets or pagination.
    var previewMode = false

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
        collectionView.alwaysBounceVertical = !previewMode
        collectionView.isScrollEnabled = !previewMode
        collectionView.transform = CGAffineTransform(scaleX: 1, y: -1)
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.prefetchDataSource = previewMode ? nil : self
        collectionView.register(ChatMessageCell.self, forCellWithReuseIdentifier: ChatMessageCell.reuseID)
        collectionView.register(ChatDayCell.self, forCellWithReuseIdentifier: ChatDayCell.reuseID)
        flight.attach(collectionView)
        flight.onStop = { [weak self] in self?.finishScrolling() }
        configureVoice()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        flight.cancel()
        bottomScroll.cancel(runCompletion: true)
        cancelTypingMorphOnDisappear()
        sticky.cancelHide()
        sticky.isVisible = false
        stickyDay.hide(animated: false)
        updateInlineDayOcclusion(animated: false)
        cancelReplySwipe()
        voicePlayer.stop()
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
        let topInsetChanged = topInset != update.topInset
        topInset = update.topInset
        composerHeight = update.composerHeight
        applyInsets(animated: false)
        updateLifted(update.lifted)
        returnSources = update.returnSources
        applyHiddenMessages(update.hiddenMessages)
        let accentChanged = update.accent != accent
        accent = update.accent
        let clearGlassChanged = update.clearGlass != clearGlass
        clearGlass = update.clearGlass
        let unsentChanged = update.unsentIDs != unsentIDs
        unsentIDs = update.unsentIDs
        let recordingChanged = updateRecording(update.peerIsRecording)
        updateUploadProgress(update.uploadProgress)
        apply(ApplyState(
            rows: update.rows,
            appearing: update.appearing,
            seenID: update.seenID,
            force: accentChanged || clearGlassChanged || unsentChanged,
            refreshCells: recordingChanged,
            rowChange: update.rowChange
        ))
        updateVoiceChrome(top: topInsetChanged, accent: accentChanged, glass: clearGlassChanged)
    }

    // MARK: - Insets and lift

    func loadOlderIfNeeded() {
        guard hasMore, !isLoadingOlder, !rows.isEmpty else { return }
        onLoadOlder?()
    }

    func row(at index: Int) -> MessageRow {
        rows[rows.index(rows.startIndex, offsetBy: index)]
    }

    /// Returns to the newest message; the feed is inverted, so the bottom is the top inset.
    /// A tap can land while the feed is still moving: stop the glide or deceleration first,
    /// otherwise it keeps writing the offset and fights the new animated scroll.
    func scrollToBottom() {
        isPinnedToBottom = true
        flight.cancel()
        collectionView.setContentOffset(collectionView.contentOffset, animated: false)
        bottomScroll.animate(to: -collectionView.contentInset.top)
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

    func mentionFailed(renderID: UUID) {
        if let cell = messageCell(for: renderID) {
            ChatMentionFeedback.shake(cell)
        }
        ChatMentionFeedback.playHaptic()
    }

    private func messageCell(for renderID: UUID) -> ChatMessageCell? {
        collectionView.visibleCells
            .compactMap { $0 as? ChatMessageCell }
            .first { $0.renderID == renderID }
    }
}
