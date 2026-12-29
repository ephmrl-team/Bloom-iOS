//
//  ChatMessageCell.swift
//  Bloom
//

import BloomCore
import UIKit

/// Everything a cell needs besides the row itself.
struct ChatCellState {
    let seenID: Int
    let lastOwnID: Int
    let lastReadOwnID: Int
    let isLifted: Bool
    /// Its bubble is flying into the thread, so the row stays empty in the feed behind.
    let isTransferred: Bool
    let accent: AppAccent
    let clearGlass: Bool
    let width: CGFloat
    let appearing: Set<UUID>
    let isStatusExpanded: Bool
    let isAfterDay: Bool
    let glassIncoming: Bool
    let isUnsent: Bool
    let onLongPress: (MessageItem, CGRect) -> Void
    let onStatusTap: (UUID) -> Void
    let onOpenThread: (Int) -> Void
    let onVoiceTap: (MediaAttachment) -> Void
    let onReplySwipe: (ChatReplySwipeEvent) -> Void
    let onOpenLink: (URL) -> Void
    let onOpenMention: (String, UUID) -> Void
    let loadPreviewImage: @MainActor (MediaAttachment) async -> UIImage?
}

/// One bubble plus the glass status pill in its corner. Frames are precomputed.
final class ChatMessageCell: UICollectionViewCell {
    static let reuseID = "ChatMessageCell"

    let bubble = ChatBubbleView()
    let typingBubble = ChatTypingBubbleView()
    let quoteView = ChatQuoteView()
    let threadView = ChatThreadBadgeView()
    let blurView = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterial))
    let statusPill = ChatStatusPillModel()
    private(set) var statusHost: ChatStatusHostView?
    var item: MessageItem?
    var onLongPress: ((MessageItem, CGRect) -> Void)?
    var onStatusTap: ((UUID) -> Void)?
    var onOpenThread: ((Int) -> Void)?
    var onVoiceTap: ((MediaAttachment) -> Void)?
    var onReplySwipe: ((ChatReplySwipeEvent) -> Void)?
    var isSwiping = false
    var swipeTranslation: CGFloat = 0
    var hasQuote = false
    var hasThread = false
    var isAppearing = false
    /// An emoji bubble has no fill, so a backdrop blur would frost the list behind it.
    var allowsBlur = true
    private var isEmojiMessage = false
    private var lastAppliedKey: ChatMessageCellAppliedKey?
    var showsStatus = false

    /// The untransformed bubble frame, so a reveal's +135 translation cannot move the pill.
    var bubbleFrame: CGRect = .zero
    var isTypingMorphing = false

    private(set) var renderID: UUID?

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.transform = CGAffineTransform(scaleX: 1, y: -1)
        // The receipt hangs a few points past the bubble, so the cell must not clip it.
        clipsToBounds = false
        contentView.clipsToBounds = false
        // Below the bubble: during the morph the message has to cover the fading typing pill,
        // otherwise its dots sit on top of an emoji-only message.
        typingBubble.isHidden = true
        contentView.addSubview(typingBubble)
        quoteView.isHidden = true
        contentView.addSubview(quoteView)
        contentView.addSubview(bubble)
        threadView.isHidden = true
        contentView.addSubview(threadView)
        quoteView.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(handleQuoteTap)))
        threadView.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(handleThreadTap)))
        blurView.layer.cornerRadius = ChatBubbleLayout.cornerRadius
        blurView.clipsToBounds = true
        blurView.isUserInteractionEnabled = false
        blurView.isHidden = true
        contentView.addSubview(blurView)

        let press = UILongPressGestureRecognizer(target: self, action: #selector(handlePress(_:)))
        press.minimumPressDuration = 0.32
        press.allowableMovement = 14
        bubble.addGestureRecognizer(press)
        installSwipeGesture()
    }

    required init?(coder: NSCoder) {
        nil
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        // The row grows upward from the composer. Pinning the typing bubble to the cell's bottom
        // makes the row-height animation move it in lockstep with the message's transform.
        guard isTypingMorphing else { return }
        let size = ChatBubbleLayout.typingSize
        typingBubble.frame = CGRect(
            x: ChatBubbleLayout.horizontalMargin,
            y: max(0, bounds.height - size.height),
            width: size.width,
            height: size.height
        )
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        layer.removeAnimation(forKey: "mentionShake")
        bubble.layer.removeAllAnimations()
        bubble.transform = .identity
        bubble.alpha = 1
        bubble.isHidden = false
        contentView.alpha = 1
        cancelSwipe(animated: false)
        cancelTypingMorph()
        blurView.isHidden = true
        blurView.alpha = 1
        blurView.transform = .identity
        isAppearing = false
        isEmojiMessage = false
        bubbleFrame = .zero
        resetReplyViews()
        resetStatus()
        item = nil
        renderID = nil
        lastAppliedKey = nil
        onLongPress = nil
        onStatusTap = nil
        onOpenThread = nil
        onVoiceTap = nil
        onReplySwipe = nil
    }

    func configure(
        row: MessageRow,
        metrics: ChatBubbleMetrics,
        state: ChatCellState
    ) {
        guard case let .message(item, isGroupStart, _) = row else { return }
        let key = appliedKey(item: item, metrics: metrics, isGroupStart: isGroupStart, state: state)
        guard key != lastAppliedKey, !isTypingMorphing else { return }
        configureActions(state)
        lastAppliedKey = key
        let previous = adopt(item)
        isEmojiMessage = metrics.emoji
        if item.isTyping {
            configureTyping(metrics: metrics, state: state, isGroupStart: isGroupStart)
        } else {
            configureMessage(
                metrics: metrics,
                state: state,
                isGroupStart: isGroupStart,
                previous: previous
            )
        }
        setLifted(state.isLifted || state.isTransferred)
    }

    /// Only the same row may morph: a reused cell can still hold the typing item while it is
    /// configured for another message, and morphing from that stale frame lands anywhere.
    private func adopt(_ item: MessageItem) -> (wasTyping: Bool, frame: CGRect) {
        let previous = (
            wasTyping: self.item?.isTyping == true && self.item?.renderID == item.renderID,
            frame: typingBubble.frame
        )
        if isTypingMorphing, self.item?.renderID != item.renderID {
            cancelTypingMorph()
        }
        if isSwiping, self.item?.renderID != item.renderID {
            cancelSwipe(animated: false)
        }
        statusHost?.isHidden = item.isTyping
        self.item = item
        renderID = item.renderID
        return previous
    }

    private func resetReplyViews() {
        for view in [quoteView, threadView] {
            view.layer.removeAllAnimations()
            view.alpha = 1
            view.transform = .identity
            view.isHidden = true
        }
        hasQuote = false
        hasThread = false
    }

    @discardableResult
    func ensureStatusHost() -> ChatStatusHostView {
        if let statusHost {
            return statusHost
        }
        let host = ChatStatusHostView(model: statusPill)
        contentView.addSubview(host)
        statusHost = host
        return host
    }

    func setStatusOnTop(_ onTop: Bool) {
        contentView.bringSubviewToFront(onTop ? (statusHost ?? bubble) : bubble)
    }

    func handleStatusLayerChange(_ onTop: Bool) {
        guard !UIAccessibility.isReduceMotionEnabled, allowsBlur else { return }
        setStatusOnTop(onTop)
    }

    func setEmojiStatus(_ phase: ChatStatusPillModel.Phase?, expandedText: String) {
        bubble.setStatus(phase, expandedText: expandedText)
    }

    func setStatusExpanded(_ expanded: Bool, animated: Bool) {
        statusPill.setExpanded(expanded, animated: animated)
        bubble.setStatusExpanded(expanded, animated: animated)
    }

    func setLifted(_ lifted: Bool) {
        if lifted {
            cancelSwipe(animated: false)
        }
        bubble.isHidden = lifted || item?.isTyping == true
        quoteView.isHidden = lifted || !hasQuote
        threadView.isHidden = lifted || !hasThread
        // `applyStatus` owns the animated hide; hiding again here would snap it shut.
        if lifted {
            statusPill.hide(animated: false)
        } else if showsStatus, !isEmojiMessage {
            setStatusOnTop(true)
            statusPill.show()
        }
        if lifted {
            blurView.isHidden = true
        }
        if !lifted, !isAppearing, !isTypingMorphing {
            bubble.alpha = 1
        }
    }
}
