//
//  AttachmentCameraCell.swift
//  Bloom
//

import UIKit

/// Square first cell of the picker: a live camera preview when available, otherwise a flat icon tile.
@MainActor
final class AttachmentCameraCell: UICollectionViewCell {
    static let reuseIdentifier = "AttachmentCameraCell"

    private let previewView = CameraPreviewView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.clipsToBounds = true
        previewView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(previewView)
        NSLayoutConstraint.activate([
            previewView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            previewView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            previewView.topAnchor.constraint(equalTo: contentView.topAnchor),
            previewView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
        ])
        isAccessibilityElement = true
        accessibilityLabel = String(localized: "Camera")
        accessibilityIdentifier = "attachmentPickerCamera"
        accessibilityTraits = .button
    }

    required init?(coder: NSCoder) {
        return nil
    }

    func detachPreview() {
        previewView.detachPreview()
    }

    func attachPreview() {
        previewView.attachPreviewIfAuthorized()
    }
}
