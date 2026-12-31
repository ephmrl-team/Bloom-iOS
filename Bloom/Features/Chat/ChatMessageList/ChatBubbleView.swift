//
//  ChatBubbleView.swift
//  Bloom
//

import BloomCore
import SwiftUI
import UIKit

/// The message bubble drawn with plain views. Every frame arrives precomputed from `ChatBubbleLayout`.
final class ChatBubbleView: UIView {
    struct GlassStyle {
        let incoming: Bool
        let clear: Bool
    }

    let background = UIView()
    var glassBackground: UIVisualEffectView?
    let textLabel = UILabel()
    let timeLabel = UILabel()
    let timePill = ChatTimePillView()
    private(set) var linkPreviewView: ChatLinkPreviewView?
    private(set) var voiceView: ChatVoiceView?
    var mediaView: ChatMediaView?
    let statusView = UIView()
    let firstCheck = UIImageView(image: UIImage(named: "checkmark")?.withRenderingMode(.alwaysTemplate))
    let secondCheck = UIImageView(image: UIImage(named: "checkmark")?.withRenderingMode(.alwaysTemplate))
    let failedLabel = UILabel()
    let spinner = UIActivityIndicatorView(style: .medium)
    var metrics: ChatBubbleMetrics?
    var isClearGlass = false
    var status: ChatStatusPillModel.Phase?
    var isOutgoing = false
    var timeText = ""
    var expandedText = ""
    var isExpanded = false
    var onTimePillTap: (() -> Void)?
    var onVoicePlay: (() -> Void)?
    var onVoiceSeek: ((Double) -> Void)?
    var onOpenLink: ((URL) -> Void)?
    var onOpenMention: ((String, UUID) -> Void)?
    var renderID: UUID?
    var loadPreviewImage: (@MainActor (MediaAttachment) async -> UIImage?)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        background.isUserInteractionEnabled = false
        addSubview(background)

        textLabel.numberOfLines = 0
        textLabel.isUserInteractionEnabled = true
        addSubview(textLabel)
        textLabel.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(handleTextTap(_:))))

        timePill.isUserInteractionEnabled = true
        timePill.isHidden = true
        addSubview(timePill)
        timePill.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(handlePillTap)))

        timeLabel.isUserInteractionEnabled = false
        addSubview(timeLabel)
        configureStatusView()
    }

    required init?(coder: NSCoder) {
        nil
    }

    @discardableResult
    func ensureLinkPreviewView() -> ChatLinkPreviewView {
        if let linkPreviewView {
            return linkPreviewView
        }
        let view = ChatLinkPreviewView()
        view.isHidden = true
        insertSubview(view, belowSubview: statusView)
        linkPreviewView = view
        return view
    }

    @discardableResult
    func ensureVoiceView() -> ChatVoiceView {
        if let voiceView {
            return voiceView
        }
        let view = ChatVoiceView()
        view.isHidden = true
        view.onPlay = { [weak self] in self?.onVoicePlay?() }
        view.onSeek = { [weak self] progress in self?.onVoiceSeek?(progress) }
        insertSubview(view, belowSubview: statusView)
        voiceView = view
        return view
    }

    func apply(item: MessageItem, metrics: ChatBubbleMetrics, accent: AppAccent, glass: GlassStyle) {
        self.metrics = metrics
        renderID = item.renderID
        isOutgoing = item.me
        setNeedsLayout()
        updateGlass(clearGlass: glass.clear)
        applyBackground(item: item, metrics: metrics, accent: accent, glass: glass.incoming)

        textLabel.textAlignment = .left
        timeLabel.font = ChatBubbleLayout.timeFont
        timeText = item.date
        if !isExpanded {
            timeLabel.text = item.date
        }
        if let voice = metrics.voice, let attachment = ChatBubbleLayout.voiceAttachment(in: item) {
            applyVoice(item: item, attachment: attachment, metrics: voice, accent: accent)
        } else if let media = metrics.media, let attachments = ChatBubbleLayout.mediaAttachments(in: item) {
            applyMedia(item: item, attachments: attachments, accent: accent, glass: glass.clear)
        } else if metrics.emoji {
            applyEmoji(item: item)
        } else if let preview = metrics.preview, item.preview != nil {
            applyPreview(item: item, metrics: preview, accent: accent, glass: glass.clear)
        } else {
            let color = item.me ? UIColor(accent.contentColor) : UIColor(Theme.colors.text)
            applyText(item: item, color: color, accent: accent)
        }
    }

    /// Emoji bubbles have no room for a separate receipt: the state lives inside the time pill.
    func setStatus(_ phase: ChatStatusPillModel.Phase?, expandedText: String = "") {
        let changed = status != phase
        status = phase
        self.expandedText = expandedText
        if phase != .read {
            isExpanded = false
        }
        updateStatusIcons(phase)
        timePill.isUserInteractionEnabled = phase == .read
        statusView.isHidden = phase == nil || isExpanded
        guard changed else {
            setNeedsLayout()
            return
        }
        animatePillLayout()
    }

    private func updateStatusIcons(_ phase: ChatStatusPillModel.Phase?) {
        let color = UIColor(Theme.colors.text)
        firstCheck.tintColor = color
        secondCheck.tintColor = color
        spinner.color = color
        failedLabel.textColor = UIColor(Theme.colors.red)
        let failed = phase == .failed
        firstCheck.isHidden = phase == nil || phase == .sending || failed
        secondCheck.isHidden = phase != .read
        spinner.isHidden = phase != .sending
        failedLabel.isHidden = !failed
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

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let metrics else { return }
        background.frame = bounds
        let radius = min(ChatBubbleLayout.cornerRadius, min(bounds.width, bounds.height) / 2)
        background.layer.cornerRadius = radius
        glassBackground?.frame = bounds
        glassBackground?.layer.cornerRadius = radius
        textLabel.frame = metrics.textFrame
        if let media = metrics.media {
            layoutMedia(media, radius: radius)
        } else if metrics.voice != nil {
            voiceView?.frame = bounds
            timeLabel.frame = metrics.timeFrame
            statusView.isHidden = true
        } else if metrics.emoji {
            layoutEmoji(metrics)
        } else if let preview = metrics.preview {
            linkPreviewView?.frame = preview.cardFrame
            timeLabel.isHidden = true
            statusView.isHidden = true
        } else {
            timeLabel.frame = metrics.timeFrame
            statusView.isHidden = true
        }
    }

    func updateVoice(
        progress: Double,
        isPlaying: Bool,
        isLoading: Bool,
        uploadProgress: Double? = nil
    ) {
        voiceView?.setState(
            progress: progress,
            isPlaying: isPlaying,
            isLoading: isLoading,
            uploadProgress: uploadProgress
        )
    }

    func updateVoiceUpload(progress: Double?) {
        voiceView?.setUploadProgress(progress)
    }
}
