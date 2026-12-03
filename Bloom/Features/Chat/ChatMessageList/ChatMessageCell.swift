//
//  ChatMessageCell.swift
//  Bloom
//

import UIKit

/// Everything a cell needs besides the row itself.
struct ChatCellState {
    let seenID: Int
    let isLifted: Bool
    let accent: AppAccent
    let width: CGFloat
}

/// One bubble plus the "Read" receipt under it. Frames are precomputed, `layoutSubviews` does nothing.
final class ChatMessageCell: UICollectionViewCell {
    static let reuseID = "ChatMessageCell"

    private let bubble = ChatBubbleView()
    private let blurView = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterial))
    private let readLabel = UILabel()
    private var item: MessageItem?
    private var onLongPress: ((MessageItem, CGRect) -> Void)?
    private var isAppearing = false
    /// An emoji bubble has no fill, so a backdrop blur would frost the list behind it.
    private var allowsBlur = true

    private(set) var renderID: UUID?

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.transform = CGAffineTransform(scaleX: 1, y: -1)

        readLabel.font = ChatBubbleLayout.readFont
        readLabel.textColor = .secondaryLabel
        readLabel.text = String(localized: "Read")
        readLabel.isHidden = true

        contentView.addSubview(bubble)
        blurView.layer.cornerRadius = ChatBubbleLayout.cornerRadius
        blurView.clipsToBounds = true
        blurView.isUserInteractionEnabled = false
        blurView.isHidden = true
        contentView.addSubview(blurView)
        contentView.addSubview(readLabel)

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
        isAppearing = false
        readLabel.isHidden = true
        item = nil
        renderID = nil
        onLongPress = nil
    }

    func configure(
        row: MessageRow,
        metrics: ChatBubbleMetrics,
        state: ChatCellState,
        onLongPress: @escaping (MessageItem, CGRect) -> Void
    ) {
        guard case let .message(item, isGroupStart, isGroupEnd) = row else { return }
        self.item = item
        self.onLongPress = onLongPress
        renderID = item.renderID

        let top = isGroupStart ? Theme.spacing.lg : Theme.spacing.micro
        let bubbleX = item.me
            ? state.width - ChatBubbleLayout.horizontalMargin - metrics.size.width
            : ChatBubbleLayout.horizontalMargin
        bubble.frame = CGRect(x: bubbleX, y: top, width: metrics.size.width, height: metrics.size.height)
        bubble.apply(item: item, metrics: metrics, accent: state.accent)
        blurView.frame = bubble.frame
        allowsBlur = !metrics.emoji
        if !isAppearing {
            blurView.isHidden = true
        }

        let showsRead = item.me && isGroupEnd && item.id > 0 && item.id <= state.seenID
        readLabel.isHidden = !showsRead
        if showsRead {
            layoutReadLabel()
        }

        setLifted(state.isLifted)
    }

    private func layoutReadLabel() {
        let size = readLabel.sizeThatFits(CGSize(
            width: ChatBubbleLayout.sideSpacer * 4,
            height: ChatBubbleLayout.readFont.lineHeight
        ))
        readLabel.frame = CGRect(
            x: bubble.frame.maxX - size.width,
            y: bubble.frame.maxY + Theme.spacing.sm,
            width: size.width,
            height: size.height
        )
    }

    func setLifted(_ lifted: Bool) {
        bubble.isHidden = lifted
        if lifted {
            blurView.isHidden = true
        }
        if !lifted, !isAppearing {
            bubble.alpha = 1
        }
    }

    func animateAppearance(completion: @escaping @MainActor @Sendable () -> Void) {
        bubble.layer.removeAllAnimations()
        // Off the current update: `willDisplay` runs inside the collection view's layout, and the
        // store change must not re-enter SwiftUI from there.
        Task { @MainActor in completion() }
        isAppearing = true
        guard !UIAccessibility.isReduceMotionEnabled else {
            fadeIn()
            return
        }
        reveal()
    }

    private func reveal() {
        // Same reveal as the SwiftUI list: opacity, a 135 pt drop and a fading blur.
        blurView.isHidden = !allowsBlur
        blurView.alpha = allowsBlur ? 1 : 0
        bubble.alpha = 0
        bubble.transform = CGAffineTransform(translationX: 0, y: 135)
        blurView.transform = bubble.transform
        let animator = UIViewPropertyAnimator(
            duration: 0.3,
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

    private func fadeIn() {
        bubble.alpha = 0
        UIView.animate(withDuration: 0.3) {
            self.bubble.alpha = 1
        } completion: { _ in
            self.isAppearing = false
        }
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

/// A day separator. The collection is inverted, so the cell is flipped too.
final class ChatDayCell: UICollectionViewCell {
    static let reuseID = "ChatDayCell"

    private let label = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.transform = CGAffineTransform(scaleX: 1, y: -1)
        label.font = ChatBubbleLayout.dayFont
        label.textColor = .secondaryLabel
        label.textAlignment = .center
        contentView.addSubview(label)
    }

    required init?(coder: NSCoder) {
        nil
    }

    func configure(title: String, width: CGFloat, height: CGFloat) {
        label.text = title
        label.frame = CGRect(x: 0, y: 0, width: width, height: height)
    }
}
