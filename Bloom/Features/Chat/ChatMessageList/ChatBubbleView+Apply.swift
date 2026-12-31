//
//  ChatBubbleView+Apply.swift
//  Bloom
//

import BloomCore
import SwiftUI
import UIKit

extension ChatBubbleView {
    func applyVoice(
        item: MessageItem,
        attachment: MediaAttachment,
        metrics: ChatVoiceMetrics,
        accent: AppAccent
    ) {
        textLabel.attributedText = nil
        linkPreviewView?.isHidden = true
        mediaView?.isHidden = true
        let voiceView = ensureVoiceView()
        voiceView.isHidden = false
        voiceView.configure(item: item, attachment: attachment, metrics: metrics, accent: accent)
        timePill.isHidden = true
        timeLabel.isHidden = false
        let color = item.me ? accent.uiContentColor : UIColor(Theme.colors.text)
        timeLabel.textColor = color.withAlphaComponent(0.5)
        setStatus(nil)
    }

    func applyEmoji(item: MessageItem) {
        textLabel.attributedText = nil
        textLabel.font = ChatBubbleLayout.rounded(size: item.emojiSize, weight: .regular)
        textLabel.text = item.content
        linkPreviewView?.isHidden = true
        voiceView?.isHidden = true
        mediaView?.isHidden = true
        timeLabel.isHidden = true
        timePill.isHidden = false
        timePill.setText(isExpanded ? expandedText : timeText, color: UIColor(Theme.colors.text))
        setStatus(nil)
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
        let linkPreviewView = ensureLinkPreviewView()
        linkPreviewView.isHidden = false
        voiceView?.isHidden = true
        mediaView?.isHidden = true
        linkPreviewView.accent = accent
        linkPreviewView.onTap = { [weak self] url in self?.onOpenLink?(url) }
        linkPreviewView.configure(
            item: item,
            metrics: metrics,
            clearGlass: glass,
            imageLoader: loadPreviewImage
        )
        setStatus(nil)
    }

    @discardableResult
    func ensureMediaView() -> ChatMediaView {
        if let mediaView {
            return mediaView
        }
        let view = ChatMediaView()
        view.isHidden = true
        insertSubview(view, belowSubview: timePill)
        mediaView = view
        return view
    }

    func applyMedia(
        item: MessageItem,
        attachments: [MediaAttachment],
        accent: AppAccent,
        glass: Bool
    ) {
        guard let media = metrics?.media else { return }
        linkPreviewView?.isHidden = true
        voiceView?.isHidden = true
        let mediaView = ensureMediaView()
        mediaView.isHidden = false
        mediaView.configure(attachments: attachments, metrics: media, imageLoader: loadPreviewImage)
        if item.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            textLabel.attributedText = nil
        } else {
            let color = item.me ? UIColor(accent.contentColor) : UIColor(Theme.colors.text)
            textLabel.attributedText = attributedText(item: item, color: color, reservesTime: false)
        }
        timeLabel.isHidden = true
        timePill.isHidden = false
        timePill.setText(timeText, color: UIColor(Theme.colors.text))
        timePill.setStyle(clearGlass: glass)
        setStatus(nil)
    }

    func applyText(item: MessageItem, color: UIColor, accent: AppAccent) {
        textLabel.attributedText = attributedText(item: item, color: color)
        linkPreviewView?.isHidden = true
        voiceView?.isHidden = true
        mediaView?.isHidden = true
        timePill.isHidden = true
        timeLabel.isHidden = false
        timeLabel.textColor = color.withAlphaComponent(0.5)
        setStatus(nil)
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
        if glassIncoming, !metrics.emoji {
            let glass = ensureGlassBackground()
            glass.isHidden = false
            glass.frame = bounds
            glass.layer.cornerRadius = radius
        } else {
            glassBackground?.isHidden = true
        }
    }

    private func ensureGlassBackground() -> UIVisualEffectView {
        if let glassBackground {
            return glassBackground
        }
        let glass = UIVisualEffectView(effect: ChatGlassEffect.effect(clearGlass: isClearGlass))
        glass.layer.cornerRadius = ChatBubbleLayout.cornerRadius
        glass.layer.cornerCurve = .continuous
        glass.clipsToBounds = true
        glass.isUserInteractionEnabled = false
        insertSubview(glass, aboveSubview: background)
        glassBackground = glass
        return glass
    }

    func updateGlass(clearGlass: Bool) {
        guard isClearGlass != clearGlass else { return }
        isClearGlass = clearGlass
        timePill.setStyle(clearGlass: clearGlass)
        glassBackground?.effect = ChatGlassEffect.effect(clearGlass: clearGlass)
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
