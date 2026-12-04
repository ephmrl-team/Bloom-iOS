//
//  ChatMessageCell.swift
//  Bloom
//

import UIKit

/// Everything a cell needs besides the row itself.
struct ChatCellState {
    let seenID: Int
    let lastOwnID: Int
    let lastReadOwnID: Int
    let isLifted: Bool
    let accent: AppAccent
    let width: CGFloat
    let appearing: Set<UUID>
    let isStatusExpanded: Bool
    let isAfterDay: Bool
    let onLongPress: (MessageItem, CGRect) -> Void
    let onStatusTap: (UUID) -> Void
}

/// One bubble plus the glass status pill in its corner. Frames are precomputed.
final class ChatMessageCell: UICollectionViewCell {
    static let reuseID = "ChatMessageCell"

    private let bubble = ChatBubbleView()
    private let blurView = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterial))
    let statusPill = ChatStatusPillModel()
    lazy var statusHost = ChatStatusHostView(model: statusPill)
    private var item: MessageItem?
    private var onLongPress: ((MessageItem, CGRect) -> Void)?
    var onStatusTap: ((UUID) -> Void)?
    private var isAppearing = false
    /// An emoji bubble has no fill, so a backdrop blur would frost the list behind it.
    private var allowsBlur = true
    private var isEmojiMessage = false
    var showsStatus = false
    /// The untransformed bubble frame, so a reveal's +135 translation cannot move the pill.
    private(set) var bubbleFrame: CGRect = .zero

    private(set) var renderID: UUID?

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.transform = CGAffineTransform(scaleX: 1, y: -1)
        // The receipt hangs a few points past the bubble, so the cell must not clip it.
        clipsToBounds = false

        contentView.addSubview(bubble)
        blurView.layer.cornerRadius = ChatBubbleLayout.cornerRadius
        blurView.clipsToBounds = true
        blurView.isUserInteractionEnabled = false
        blurView.isHidden = true
        contentView.addSubview(blurView)
        contentView.addSubview(statusHost)

        let press = UILongPressGestureRecognizer(target: self, action: #selector(handlePress(_:)))
        press.minimumPressDuration = 0.32
        press.allowableMovement = 14
        bubble.addGestureRecognizer(press)
    }

    required init?(coder: NSCoder) {
        nil
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        bubble.layer.removeAllAnimations()
        bubble.transform = .identity
        bubble.alpha = 1
        bubble.isHidden = false
        blurView.isHidden = true
        blurView.alpha = 1
        blurView.transform = .identity
        isAppearing = false
        isEmojiMessage = false
        bubbleFrame = .zero
        statusPill.reset()
        bubble.onTimePillTap = nil
        statusHost.layer.removeAllAnimations()
        statusHost.transform = .identity
        statusHost.isHidden = true
        showsStatus = false
        item = nil
        renderID = nil
        onLongPress = nil
        onStatusTap = nil
    }

    func configure(
        row: MessageRow,
        metrics: ChatBubbleMetrics,
        state: ChatCellState
    ) {
        guard case let .message(item, isGroupStart, _) = row else { return }
        statusHost.isHidden = false
        self.item = item
        onLongPress = state.onLongPress
        onStatusTap = state.onStatusTap
        renderID = item.renderID
        isEmojiMessage = metrics.emoji
        bubble.onTimePillTap = { [weak self] in
            guard let self, let renderID = self.renderID else { return }
            self.onStatusTap?(renderID)
        }
        statusPill.onLayerChange = { [weak self] in self?.handleStatusLayerChange($0) }

        layoutBubble(metrics: metrics, state: state, isGroupStart: isGroupStart)
        bubble.apply(item: item, metrics: metrics, accent: state.accent)
        allowsBlur = !metrics.emoji
        if !isAppearing {
            blurView.isHidden = true
        }
        // Prepared before the cell is in the hierarchy: an animator started in `willDisplay`
        // does not run yet and snaps straight to the final frame.
        if state.appearing.contains(item.renderID) {
            prepareAppearance()
        }

        applyStatus(item: item, metrics: metrics, state: state)
        setLifted(state.isLifted)
    }

    private func layoutBubble(metrics: ChatBubbleMetrics, state: ChatCellState, isGroupStart: Bool) {
        let top = state.isAfterDay ? 0 : (isGroupStart ? Theme.spacing.lg : Theme.spacing.micro)
        let bubbleX = item?.me == true
            ? state.width - ChatBubbleLayout.horizontalMargin - metrics.size.width
            : ChatBubbleLayout.horizontalMargin
        // A reconfigure during the reveal (a pending message becoming the server one) can change
        // the bubble's height. Set bounds/center, not frame: assigning a frame while translated
        // cancels the +135 offset and the reveal snaps.
        let frame = CGRect(x: bubbleX, y: top, width: metrics.size.width, height: metrics.size.height)
        bubbleFrame = frame
        bubble.bounds = CGRect(origin: .zero, size: frame.size)
        bubble.center = CGPoint(x: frame.midX, y: frame.midY)
        blurView.bounds = bubble.bounds
        blurView.center = bubble.center
    }

    func setStatusOnTop(_ onTop: Bool) {
        contentView.bringSubviewToFront(onTop ? statusHost : bubble)
    }

    private func handleStatusLayerChange(_ onTop: Bool) {
        guard !UIAccessibility.isReduceMotionEnabled, allowsBlur else { return }
        setStatusOnTop(onTop)
    }

    func setEmojiStatus(_ phase: ChatStatusPillModel.Phase?, accent: AppAccent, expandedText: String) {
        bubble.setStatus(phase, accent: accent, expandedText: expandedText)
    }

    func setStatusExpanded(_ expanded: Bool, animated: Bool) {
        statusPill.setExpanded(expanded, animated: animated)
        bubble.setStatusExpanded(expanded, animated: animated)
    }

    func setLifted(_ lifted: Bool) {
        bubble.isHidden = lifted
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
        if !lifted, !isAppearing {
            bubble.alpha = 1
        }
    }

    /// Starts the reveal already transparent and translated, so the first frame does not pop.
    private func prepareAppearance() {
        guard !isAppearing else { return }
        isAppearing = true
        bubble.layer.removeAllAnimations()
        bubble.alpha = 0
        bubble.transform = CGAffineTransform(translationX: 0, y: 135)
        blurView.isHidden = !allowsBlur
        blurView.alpha = allowsBlur ? 1 : 0
        blurView.transform = bubble.transform
    }

    func animateAppearance(completion: @escaping @MainActor @Sendable () -> Void) {
        prepareAppearance()
        guard isAppearing else { return }
        if showsStatus {
            // Let the hidden first frame render, otherwise SwiftUI inserts the pill already
            // at its final scale/opacity and the appearance pops instead of animating.
            let pill = statusPill
            Task { @MainActor in
                await Task.yield()
                pill.playAppearance(rise: 24)
            }
        }
        // Off the current update: `willDisplay` runs inside the collection view's layout, and the
        // store change must not re-enter SwiftUI from there.
        Task { @MainActor in completion() }
        reveal()
    }

    private func reveal() {
        // Same reveal as the SwiftUI list: opacity, a 135 pt rise and a fading blur. The content
        // view is flipped, so a positive y starts the bubble under the composer.
        blurView.isHidden = !allowsBlur
        blurView.alpha = allowsBlur ? 1 : 0
        bubble.alpha = 0
        bubble.transform = CGAffineTransform(translationX: 0, y: 135)
        blurView.transform = bubble.transform
        let animator = UIViewPropertyAnimator(
            duration: 0.375,
            timingParameters: UISpringTimingParameters(dampingRatio: 1)
        )
        animator.addAnimations {
            self.bubble.alpha = 1
            self.bubble.transform = .identity
            self.blurView.alpha = 0
            self.blurView.transform = .identity
        }
        animator.addCompletion { _ in
            self.isAppearing = false
            self.blurView.isHidden = true
            self.blurView.alpha = 1
        }
        animator.startAnimation()
    }

    @objc private func handlePress(_ gesture: UILongPressGestureRecognizer) {
        guard let item else { return }
        switch gesture.state {
        case .began:
            UIView.animate(withDuration: 0.12) {
                self.bubble.alpha = 0.55
            }
            onLongPress?(item, bubble.convert(bubble.bounds, to: nil).standardized)
        case .ended, .cancelled, .failed:
            UIView.animate(withDuration: 0.12) {
                self.bubble.alpha = 1
            }
        default:
            break
        }
    }
}
