//
//  ChatBubbleView.swift
//  Bloom
//

import SwiftUI
import UIKit

/// The message bubble drawn with plain views. Every frame arrives precomputed from `ChatBubbleLayout`.
final class ChatBubbleView: UIView {
    private let background = UIView()
    private let textLabel = UILabel()
    private let timeLabel = UILabel()
    private let pill = UIVisualEffectView(effect: UIGlassEffect(style: .regular))
    private let statusView = UIView()
    private let firstCheck = UIImageView(image: UIImage(named: "checkmark")?.withRenderingMode(.alwaysTemplate))
    private let secondCheck = UIImageView(image: UIImage(named: "checkmark")?.withRenderingMode(.alwaysTemplate))
    private let spinner = UIActivityIndicatorView(style: .medium)
    private var metrics: ChatBubbleMetrics?
    private var isClearGlass = false
    private var status: ChatStatusPillModel.Phase?
    private var timeText = ""
    private var expandedText = ""
    private var isExpanded = false
    var onTimePillTap: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        background.isUserInteractionEnabled = false
        addSubview(background)

        textLabel.numberOfLines = 0
        textLabel.isUserInteractionEnabled = false
        addSubview(textLabel)

        pill.layer.cornerRadius = ChatBubbleLayout.emojiPillCornerRadius
        pill.layer.cornerCurve = .continuous
        pill.clipsToBounds = true
        pill.isUserInteractionEnabled = false
        addSubview(pill)
        pill.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(handlePillTap)))

        timeLabel.isUserInteractionEnabled = false
        addSubview(timeLabel)

        statusView.isUserInteractionEnabled = false
        for check in [firstCheck, secondCheck] {
            check.contentMode = .scaleAspectFit
            statusView.addSubview(check)
        }
        spinner.frame = CGRect(x: 0, y: 0, width: 20, height: 20)
        spinner.transform = CGAffineTransform(scaleX: 0.45, y: 0.45)
        statusView.addSubview(spinner)
        statusView.isHidden = true
        addSubview(statusView)
    }

    required init?(coder: NSCoder) {
        nil
    }

    func apply(item: MessageItem, metrics: ChatBubbleMetrics, accent: AppAccent) {
        let textColor = item.me ? UIColor(accent.contentColor) : UIColor(Theme.colors.text)
        self.metrics = metrics
        setNeedsLayout()

        background.isHidden = metrics.emoji
        background.backgroundColor = item.me ? UIColor(accent.color) : .secondarySystemBackground
        background.layer.cornerRadius = ChatBubbleLayout.cornerRadius

        textLabel.textAlignment = .left
        timeLabel.font = ChatBubbleLayout.timeFont
        timeText = item.date
        if !isExpanded {
            timeLabel.text = item.date
        }

        if metrics.emoji {
            textLabel.attributedText = nil
            textLabel.font = ChatBubbleLayout.rounded(size: item.emojiSize, weight: .regular)
            textLabel.text = item.content
            pill.isHidden = false
            updateGlass()
            timeLabel.textColor = UIColor(Theme.colors.text)
        } else {
            textLabel.attributedText = attributedText(item: item, color: textColor)
            pill.isHidden = true
            timeLabel.textColor = textColor.withAlphaComponent(0.5)
            setStatus(nil, accent: accent)
        }
    }

    private func updateGlass() {
        let clear = UserDefaults.standard.bool(forKey: ClearGlassSetting.storageKey)
        guard isClearGlass != clear else { return }
        isClearGlass = clear
        pill.effect = UIGlassEffect(style: clear ? .clear : .regular)
    }

    /// Emoji bubbles have no room for a separate receipt: the state lives inside the time pill.
    func setStatus(_ phase: ChatStatusPillModel.Phase?, accent: AppAccent, expandedText: String = "") {
        let changed = status != phase
        status = phase
        self.expandedText = expandedText
        if phase != .read {
            isExpanded = false
        }
        updateStatusIcons(phase, accent: accent)
        pill.isUserInteractionEnabled = phase == .read
        statusView.isHidden = phase == nil || isExpanded
        guard changed else {
            setNeedsLayout()
            return
        }
        animatePillLayout()
    }

    private func updateStatusIcons(_ phase: ChatStatusPillModel.Phase?, accent: AppAccent) {
        let color = UIColor(accent.contentColor)
        firstCheck.tintColor = color
        secondCheck.tintColor = color
        spinner.color = color
        firstCheck.isHidden = phase == nil || phase == .sending
        secondCheck.isHidden = phase != .read
        spinner.isHidden = phase != .sending
        if phase == .sending {
            spinner.startAnimating()
        } else {
            spinner.stopAnimating()
        }
    }

    func setStatusExpanded(_ expanded: Bool, animated: Bool) {
        let target = expanded && status == .read
        guard target != isExpanded else { return }
        isExpanded = target
        statusView.isHidden = status == nil || target
        guard animated else {
            setNeedsLayout()
            layoutIfNeeded()
            return
        }
        animatePillLayout()
    }

    /// SwiftUI's `.spring(response: 0.34, dampingFraction: 0.68)` as UIKit spring constants, so the
    /// emoji time pill expands on the same curve as the separate receipt pill.
    private static let expandSpring: UISpringTimingParameters = {
        let response: CGFloat = 0.34
        let dampingFraction: CGFloat = 0.68
        let frequency = 2 * CGFloat.pi / response
        return UISpringTimingParameters(
            mass: 1,
            stiffness: frequency * frequency,
            damping: 2 * frequency * dampingFraction,
            initialVelocity: .zero
        )
    }()

    private func animatePillLayout() {
        setNeedsLayout()
        let animator = UIViewPropertyAnimator(duration: 0, timingParameters: Self.expandSpring)
        animator.isUserInteractionEnabled = true
        animator.addAnimations { self.layoutIfNeeded() }
        animator.startAnimation()
    }

    @objc private func handlePillTap() {
        guard status == .read else { return }
        onTimePillTap?()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let metrics else { return }
        background.frame = bounds
        textLabel.frame = metrics.textFrame
        if metrics.emoji {
            layoutEmoji(metrics)
        } else {
            timeLabel.frame = metrics.timeFrame
            statusView.isHidden = true
        }
    }

    private func layoutEmoji(_ metrics: ChatBubbleMetrics) {
        let height = isExpanded ? max(ChatStatusPillView.expandedHeight, metrics.timeFrame.height) : metrics.timeFrame
            .height
        let textWidth = ceil((expandedText as NSString).size(withAttributes: [.font: ChatBubbleLayout.timeFont]).width)
        let width = isExpanded ? textWidth + 20 : metrics.timeFrame.width + (status == nil ? 0 : 18)
        let pillFrame = CGRect(
            x: bounds.width - width,
            y: metrics.timeFrame.maxY - height,
            width: width,
            height: height
        )
        pill.frame = pillFrame
        // A radius larger than half the height is not clamped by Core Animation and breaks the shape.
        pill.layer.cornerRadius = pillFrame.height / 2
        timeLabel.text = isExpanded ? expandedText : timeText
        timeLabel.frame = isExpanded
            ? pillFrame.insetBy(dx: 10, dy: 5)
            : CGRect(
                x: pillFrame.minX + 10,
                y: pillFrame.minY + 5,
                width: metrics.timeFrame.width - 20,
                height: pillFrame.height - 10
            )
        statusView.isHidden = status == nil || isExpanded
        guard !isExpanded else { return }
        layoutStatus(pillFrame)
    }

    private func layoutStatus(_ pillFrame: CGRect) {
        let trailing: CGFloat = status == .sending ? 26 : 24
        statusView.frame = CGRect(x: pillFrame.maxX - trailing, y: pillFrame.midY - 6, width: 16, height: 12)
        firstCheck.frame = CGRect(x: status == .read ? 0 : 2, y: 0, width: 12, height: 12)
        secondCheck.frame = CGRect(x: 4, y: 0, width: 12, height: 12)
        spinner.center = CGPoint(x: statusView.bounds.midX, y: statusView.bounds.midY)
    }

    private func attributedText(item: MessageItem, color: UIColor) -> NSAttributedString {
        let text = NSMutableAttributedString(attributedString: ChatBubbleLayout.text(for: item))
        let full = NSRange(location: 0, length: text.length)
        text.addAttribute(.foregroundColor, value: color, range: full)
        // The timestamp is reserved in the text so the bubble never grows, but drawn by the overlay.
        let contentLength = (item.content as NSString).length
        if contentLength < text.length {
            text.addAttribute(
                .foregroundColor,
                value: UIColor.clear,
                range: NSRange(location: contentLength, length: text.length - contentLength)
            )
        }
        return text
    }
}
