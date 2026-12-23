//
//  ChatLinkPreviewView.swift
//  Bloom
//

import BloomCore
import SwiftUI
import UIKit

/// The link preview card inside a message bubble.
final class ChatLinkPreviewView: UIView {
    private let background = UIView()
    private let titleLabel = UILabel()
    private let descriptionLabel = UILabel()
    private let siteLabel = UILabel()
    private let imageView = UIImageView()
    private let timePill = ChatTimePillView()
    private var metrics: ChatLinkPreviewMetrics?
    private var imageTask: Task<Void, Never>?
    private var placeholderTask: Task<Void, Never>?
    private var imageID: String?
    private var attemptedID: String?
    private var hasLoadedImage = false
    private var url: URL?
    private var isOutgoing = false
    var accent: AppAccent = .blue
    var onTap: ((URL) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        layer.cornerRadius = ChatBubbleLayout.previewCornerRadius
        layer.cornerCurve = .continuous
        clipsToBounds = true
        background.isUserInteractionEnabled = false
        background.layer.cornerRadius = ChatBubbleLayout.previewCornerRadius
        background.layer.cornerCurve = .continuous
        addSubview(background)
        configureLabels()
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.layer.cornerRadius = ChatBubbleLayout.previewCornerRadius
        imageView.layer.cornerCurve = .continuous
        imageView.backgroundColor = UIColor(Theme.colors.foregroundTransparent)
        addSubview(imageView)
        addSubview(timePill)
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(handleTap)))
    }

    private func configureLabels() {
        titleLabel.font = ChatBubbleLayout.previewTitleFont
        titleLabel.textColor = UIColor(Theme.colors.text)
        titleLabel.numberOfLines = 2
        addSubview(titleLabel)
        descriptionLabel.font = ChatBubbleLayout.previewDescriptionFont
        descriptionLabel.textColor = UIColor(Theme.colors.secondaryText)
        descriptionLabel.numberOfLines = 2
        addSubview(descriptionLabel)
        siteLabel.font = ChatBubbleLayout.previewSiteFont
        siteLabel.textColor = UIColor(Theme.colors.secondaryText)
        siteLabel.numberOfLines = 1
        addSubview(siteLabel)
    }

    required init?(coder: NSCoder) {
        nil
    }

    func configure(
        item: MessageItem,
        metrics: ChatLinkPreviewMetrics,
        clearGlass: Bool,
        imageLoader: (@MainActor (MediaAttachment) async -> UIImage?)? = nil
    ) {
        guard let preview = item.preview else { return }
        if self.metrics != metrics {
            self.metrics = metrics
            setNeedsLayout()
        }
        url = URL(string: preview.url)
        isOutgoing = item.me
        applyColors()
        setText(preview.title, on: titleLabel)
        setText(preview.description, on: descriptionLabel)
        setText(preview.siteName, on: siteLabel)
        timePill.setText(item.date, color: UIColor(Theme.colors.text))
        timePill.setStyle(clearGlass: clearGlass)
        loadImage(preview.image, loader: imageLoader)
    }

    private func applyColors() {
        if isOutgoing {
            let base = accent.color
            let content = UIColor(accent.contentColor)
            background.backgroundColor = UIColor(Theme.colors.shiftedPreviewBackground(from: base, accent: accent))
            titleLabel.textColor = content
            descriptionLabel.textColor = content.withAlphaComponent(0.8)
            siteLabel.textColor = content.withAlphaComponent(0.8)
        } else {
            background.backgroundColor = UIColor(Theme.colors.linkPreviewBackground)
            titleLabel.textColor = UIColor(Theme.colors.text)
            descriptionLabel.textColor = UIColor(Theme.colors.secondaryText)
            siteLabel.textColor = UIColor(Theme.colors.secondaryText)
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        background.frame = bounds
        guard let metrics else { return }
        titleLabel.frame = metrics.titleFrame ?? .zero
        descriptionLabel.frame = metrics.descriptionFrame ?? .zero
        siteLabel.frame = metrics.siteFrame ?? .zero
        imageView.frame = metrics.imageFrame ?? .zero
        timePill.frame = metrics.timePillFrame
    }

    private func loadImage(_ attachment: MediaAttachment?, loader: (@MainActor (MediaAttachment) async -> UIImage?)?) {
        guard let attachment else {
            clearImage()
            return
        }
        let id = attachment.id
        imageView.isHidden = false
        if imageID == id, hasLoadedImage || imageTask != nil || placeholderTask != nil || attemptedID == id {
            return
        }
        imageID = id
        attemptedID = id
        hasLoadedImage = false
        imageTask?.cancel()
        imageTask = nil
        placeholderTask?.cancel()
        placeholderTask = nil
        imageView.image = nil
        if let cached = ChatLinkPreviewImageLoader.cached(id) {
            imageView.image = cached
            hasLoadedImage = true
            return
        }
        showThumbhash(attachment.thumbhash, id: id)
        guard let loader else { return }
        startLoad(attachment, id: id, loader: loader)
    }

    private func showThumbhash(_ thumbhash: String?, id: String) {
        guard let thumbhash, !thumbhash.isEmpty else { return }
        if let cached = AvatarImageStore.shared.cachedPlaceholder(for: thumbhash) {
            imageView.image = cached
            return
        }
        placeholderTask = Task { [weak self] in
            let image = await AvatarImageStore.shared.placeholder(for: thumbhash)
            guard !Task.isCancelled, let self, self.imageID == id, !self.hasLoadedImage else { return }
            self.placeholderTask = nil
            if let image {
                self.setImage(image, animated: true)
            }
        }
    }

    private func clearImage() {
        imageTask?.cancel()
        imageTask = nil
        placeholderTask?.cancel()
        placeholderTask = nil
        imageID = nil
        attemptedID = nil
        hasLoadedImage = false
        imageView.image = nil
        imageView.isHidden = true
    }

    private func startLoad(
        _ attachment: MediaAttachment,
        id: String,
        loader: @escaping @MainActor (MediaAttachment) async -> UIImage?
    ) {
        imageTask = Task { [weak self] in
            let image = await ChatLinkPreviewImageLoader.image(for: attachment, loader: loader)
            guard !Task.isCancelled, let self, self.imageID == id else { return }
            self.imageTask = nil
            guard let image else { return }
            self.hasLoadedImage = true
            self.placeholderTask?.cancel()
            self.placeholderTask = nil
            self.setImage(image, animated: true)
        }
    }

    private func setImage(_ image: UIImage?, animated: Bool) {
        guard imageView.image !== image else { return }
        guard animated else {
            imageView.image = image
            return
        }
        UIView.transition(
            with: imageView,
            duration: 0.25,
            options: [.transitionCrossDissolve, .allowUserInteraction]
        ) {
            self.imageView.image = image
        }
    }

    private func setText(_ value: String?, on label: UILabel) {
        let text = nonEmpty(value)
        if label.text != text {
            label.text = text
        }
    }

    @objc private func handleTap() {
        guard let url, let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" else { return }
        onTap?(url)
    }

    private func nonEmpty(_ value: String?) -> String? {
        let trimmed = (value ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
