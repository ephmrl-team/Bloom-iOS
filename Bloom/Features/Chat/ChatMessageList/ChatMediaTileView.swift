//
//  ChatMediaTileView.swift
//  Bloom
//

import BloomCore
import SwiftUI
import UIKit

/// One photo or video thumbnail inside a media bubble.
@MainActor
final class ChatMediaTileView: UIView {
    private let imageView = UIImageView()
    private let playView = UIImageView(image: UIImage(named: "play")?.withRenderingMode(.alwaysTemplate))
    private let durationBadge = AttachmentDurationBadge()
    private var imageTask: Task<Void, Never>?
    private var placeholderTask: Task<Void, Never>?
    private var imageID: String?
    private var hasLoadedImage = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        clipsToBounds = true
        backgroundColor = UIColor(Theme.colors.foregroundTransparent)
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        addSubview(imageView)
        playView.contentMode = .scaleAspectFit
        playView.tintColor = .white
        playView.isHidden = true
        addSubview(playView)
        durationBadge.isHidden = true
        addSubview(durationBadge)
    }

    required init?(coder: NSCoder) {
        nil
    }

    func configure(
        attachment: MediaAttachment,
        imageLoader: (@MainActor (MediaAttachment) async -> UIImage?)?
    ) {
        let id = attachment.id
        let isVideo = attachment.kind == "video"
        durationBadge.configure(duration: isVideo ? attachment.durationMs.map { Double($0) / 1000 } : nil)
        playView.isHidden = !isVideo
        guard imageID != id else { return }
        reset()
        imageID = id
        if let cached = ChatLinkPreviewImageLoader.cached(id) {
            imageView.image = cached
            hasLoadedImage = true
            return
        }
        showThumbhash(attachment.thumbhash, id: id)
        guard !isVideo, let imageLoader else { return }
        imageTask = Task { [weak self] in
            let image = await ChatLinkPreviewImageLoader.image(for: attachment, loader: imageLoader)
            guard !Task.isCancelled, let self, self.imageID == id else { return }
            self.imageTask = nil
            guard let image else { return }
            self.hasLoadedImage = true
            self.placeholderTask?.cancel()
            self.placeholderTask = nil
            self.setImage(image, animated: true)
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        imageView.frame = bounds
        let side = min(28, bounds.height)
        playView.frame = CGRect(
            x: (bounds.width - side) / 2,
            y: (bounds.height - side) / 2,
            width: side,
            height: side
        )
        let badge = durationBadge.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
        durationBadge.frame = CGRect(
            x: bounds.width - badge.width - Theme.spacing.micro,
            y: bounds.height - badge.height - Theme.spacing.micro,
            width: badge.width,
            height: badge.height
        )
    }

    private func reset() {
        imageTask?.cancel()
        imageTask = nil
        placeholderTask?.cancel()
        placeholderTask = nil
        hasLoadedImage = false
        imageView.image = nil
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

    private func setImage(_ image: UIImage, animated: Bool) {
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
}
