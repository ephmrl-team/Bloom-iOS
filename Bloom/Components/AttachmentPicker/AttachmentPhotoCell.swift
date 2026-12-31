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
    private let checkboxHost = UIHostingController(
        rootView: SelectionCheckbox(isChecked: false, tint: Theme.colors.blue)
    )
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
        configureCheckbox()
        configureConstraints()
        isAccessibilityElement = true
        accessibilityLabel = String(localized: "Photo")
        accessibilityTraits = .button
    }

    private func configureCheckbox() {
        checkboxHost.view.backgroundColor = .clear
        checkboxHost.view.isUserInteractionEnabled = false
        checkboxHost.view.isHidden = true
        checkboxHost.view.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(checkboxHost.view)
        NSLayoutConstraint.activate([
            checkboxHost.view.trailingAnchor.constraint(
                equalTo: contentView.trailingAnchor,
                constant: -Theme.spacing.micro
            ),
            checkboxHost.view.topAnchor.constraint(
                equalTo: contentView.topAnchor,
                constant: Theme.spacing.micro
            ),
            checkboxHost.view.widthAnchor.constraint(equalToConstant: SettingsLayout.badgeSize),
            checkboxHost.view.heightAnchor.constraint(equalToConstant: SettingsLayout.badgeSize),
        ])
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
        checkboxHost.view.isHidden = true
        checkboxHost.rootView = SelectionCheckbox(isChecked: false, tint: Theme.colors.blue)
        accessibilityTraits = .button
        assetIdentifier = ""
        library = nil
    }

    func configure(
        asset: PHAsset,
        library: AttachmentPhotoLibrary,
        targetSize: CGSize,
        allowsMultipleSelection: Bool = false,
        isSelected: Bool = false
    ) {
        let identifier = asset.localIdentifier
        durationBadge.configure(duration: asset.mediaType == .video ? asset.duration : nil)
        applySelectionUI(allowsMultipleSelection: allowsMultipleSelection, isSelected: isSelected)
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

    private func applySelectionUI(allowsMultipleSelection: Bool, isSelected: Bool) {
        checkboxHost.view.isHidden = !allowsMultipleSelection
        checkboxHost.rootView = SelectionCheckbox(isChecked: isSelected, tint: Theme.colors.blue)
        accessibilityTraits = isSelected ? [.button, .selected] : .button
    }

    func setSelected(_ selected: Bool) {
        checkboxHost.rootView = SelectionCheckbox(isChecked: selected, tint: Theme.colors.blue)
        accessibilityTraits = selected ? [.button, .selected] : .button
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
