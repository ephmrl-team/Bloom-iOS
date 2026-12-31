//
//  ChatMediaView.swift
//  Bloom
//

import BloomCore
import UIKit

/// Lays out the photo/video tiles of a media bubble using precomputed frames.
@MainActor
final class ChatMediaView: UIView {
    private var tiles: [ChatMediaTileView] = []
    private var metrics: ChatMediaMetrics?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        clipsToBounds = true
    }

    required init?(coder: NSCoder) {
        nil
    }

    func configure(
        attachments: [MediaAttachment],
        metrics: ChatMediaMetrics,
        imageLoader: (@MainActor (MediaAttachment) async -> UIImage?)?
    ) {
        self.metrics = metrics
        while tiles.count < attachments.count {
            let tile = ChatMediaTileView()
            addSubview(tile)
            tiles.append(tile)
        }
        let radius = attachments.count == 1 ? ChatBubbleLayout.cornerRadius : Theme.radius.sm
        for (index, tile) in tiles.enumerated() {
            guard index < attachments.count else {
                tile.isHidden = true
                continue
            }
            tile.isHidden = false
            tile.layer.cornerRadius = radius
            tile.layer.cornerCurve = .continuous
            tile.configure(attachment: attachments[index], imageLoader: imageLoader)
        }
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let metrics else { return }
        for (index, tile) in tiles.enumerated() where index < metrics.tiles.count {
            tile.frame = metrics.tiles[index]
        }
    }
}
