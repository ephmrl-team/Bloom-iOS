//
//  AttachmentPhotoCell.swift
//  Bloom
//

import Foundation
import Photos
import SwiftUI
import UIKit

/// One square photo-library thumbnail. PhotoKit delivers a fast degraded frame first and a crisp
/// frame afterwards; both update the image view directly on the main actor.
@MainActor
final class AttachmentPhotoCell: UICollectionViewCell {
    static let reuseIdentifier = "AttachmentPhotoCell"

    private let imageView = UIImageView()
    private let durationBadge = AttachmentDurationBadge()
    private weak var library: AttachmentPhotoLibrary?
    private var requestID: PHImageRequestID = 0
    private var assetIdentifier = ""

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.backgroundColor = UIColor(Theme.colors.secondaryBackground)
        contentView.clipsToBounds = true
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        contentView.addSubview(imageView)
        contentView.addSubview(durationBadge)
        configureConstraints()
        isAccessibilityElement = true
        accessibilityLabel = String(localized: "Photo")
        accessibilityTraits = .button
    }

    private func configureConstraints() {
        imageView.translatesAutoresizingMaskIntoConstraints = false
        durationBadge.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            imageView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            imageView.topAnchor.constraint(equalTo: contentView.topAnchor),
            imageView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
            durationBadge.trailingAnchor.constraint(
                equalTo: contentView.trailingAnchor,
                constant: -Theme.spacing.micro
            ),
            durationBadge.bottomAnchor.constraint(
                equalTo: contentView.bottomAnchor,
                constant: -Theme.spacing.micro
            ),
        ])
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        cancelRequest()
        imageView.image = nil
        durationBadge.configure(duration: nil)
        assetIdentifier = ""
        library = nil
    }

    func configure(asset: PHAsset, library: AttachmentPhotoLibrary, targetSize: CGSize) {
        let identifier = asset.localIdentifier
        durationBadge.configure(duration: asset.mediaType == .video ? asset.duration : nil)
        if assetIdentifier == identifier, imageView.image != nil {
            return
        }
        cancelRequest()
        self.library = library
        assetIdentifier = identifier
        if let cached = library.cachedImage(for: asset) {
            imageView.image = cached
            if library.isHighQualityCached(for: asset) {
                return
            }
        } else {
            imageView.image = nil
        }
        requestID = library.requestThumbnail(for: asset, targetSize: targetSize) { [weak self] update in
            guard let self, self.assetIdentifier == asset.localIdentifier else { return }
            self.imageView.image = update.image
            if !update.isDegraded {
                self.requestID = 0
            }
        }
    }

    func cancelPendingRequest() {
        cancelRequest()
    }

    private func cancelRequest() {
        guard requestID != 0 else { return }
        library?.cancel(requestID)
        requestID = 0
    }
}
