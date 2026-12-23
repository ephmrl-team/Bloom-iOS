//
//  ChatBubbleView+Apply.swift
//  Bloom
//

import BloomCore
import SwiftUI
import UIKit

extension ChatBubbleView {
    func applyEmoji(item: MessageItem, accent: AppAccent) {
        textLabel.attributedText = nil
        textLabel.font = ChatBubbleLayout.rounded(size: item.emojiSize, weight: .regular)
        textLabel.text = item.content
        linkPreviewView.isHidden = true
        timeLabel.isHidden = true
        timePill.isHidden = false
        timePill.setText(isExpanded ? expandedText : timeText, color: UIColor(Theme.colors.text))
        setStatus(nil, accent: accent)
    }

    func applyPreview(
        item: MessageItem,
        metrics: ChatLinkPreviewMetrics,
        accent: AppAccent,
        glass: Bool
    ) {
        guard item.preview != nil else { return }
        let color = item.me ? UIColor(accent.contentColor) : UIColor(Theme.colors.text)
        textLabel.attributedText = attributedText(item: item, color: color, reservesTime: false)
        timeLabel.isHidden = true
        timePill.isHidden = true
        linkPreviewView.isHidden = false
        linkPreviewView.accent = accent
        linkPreviewView.onTap = { [weak self] url in self?.onOpenLink?(url) }
        linkPreviewView.configure(
            item: item,
            metrics: metrics,
            clearGlass: glass,
            imageLoader: loadPreviewImage
        )
        setStatus(nil, accent: accent)
    }

    func applyText(item: MessageItem, color: UIColor, accent: AppAccent) {
        textLabel.attributedText = attributedText(item: item, color: color)
        linkPreviewView.isHidden = true
        timePill.isHidden = true
        timeLabel.isHidden = false
        timeLabel.textColor = color.withAlphaComponent(0.5)
        setStatus(nil, accent: accent)
    }

    func applyBackground(
        item: MessageItem,
        metrics: ChatBubbleMetrics,
        accent: AppAccent,
        glass: Bool
    ) {
        let glassIncoming = glass && !item.me
        background.isHidden = metrics.emoji || glassIncoming
        background.backgroundColor = item.me ? UIColor(accent.color) : UIColor(Theme.colors.secondaryBackground)
        let radius = min(ChatBubbleLayout.cornerRadius, min(metrics.size.width, metrics.size.height) / 2)
        background.layer.cornerRadius = radius
        background.layer.cornerCurve = .continuous
        glassBackground.isHidden = !glassIncoming || metrics.emoji
    }

    func configureGlass() {
        glassBackground.layer.cornerRadius = ChatBubbleLayout.cornerRadius
        glassBackground.layer.cornerCurve = .continuous
        glassBackground.clipsToBounds = true
        glassBackground.isUserInteractionEnabled = false
        glassBackground.isHidden = true
        addSubview(glassBackground)
    }

    func updateGlass(clearGlass: Bool) {
        guard isClearGlass != clearGlass else { return }
        isClearGlass = clearGlass
        timePill.setStyle(clearGlass: clearGlass)
        glassBackground.effect = ChatGlassEffect.effect(clearGlass: clearGlass)
    }

    func configureStatusView() {
        statusView.isUserInteractionEnabled = false
        for check in [firstCheck, secondCheck] {
            check.contentMode = .scaleAspectFit
            statusView.addSubview(check)
        }
        spinner.frame = CGRect(x: 0, y: 0, width: 20, height: 20)
        spinner.transform = CGAffineTransform(scaleX: 0.45, y: 0.45)
        statusView.addSubview(spinner)
        failedLabel.text = "!"
        failedLabel.font = ChatBubbleLayout.rounded(size: 13, weight: .bold)
        failedLabel.textAlignment = .center
        failedLabel.isHidden = true
        statusView.addSubview(failedLabel)
        statusView.isHidden = true
        addSubview(statusView)
    }

    @objc func handlePillTap() {
        guard status == .read else { return }
        onTimePillTap?()
    }

    func animatePillLayout() {
        setNeedsLayout()
        let animator = UIViewPropertyAnimator(duration: 0, timingParameters: Self.expandSpring)
        animator.isUserInteractionEnabled = true
        animator.addAnimations { self.layoutIfNeeded() }
        animator.startAnimation()
    }
}
