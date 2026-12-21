//
//  AttachmentActionCell.swift
//  Bloom
//

import SwiftUI
import UIKit

/// Flat square action tile used for the camera-adjacent use-case actions (such as avatar reset).
@MainActor
final class AttachmentActionCell: UICollectionViewCell {
    static let reuseIdentifier = "AttachmentActionCell"

    private let iconView = UIImageView()
    private let titleLabel = UILabel()
    private let stack = UIStackView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.backgroundColor = UIColor(Theme.colors.secondaryBackground)
        configureIcon()
        configureTitle()
        configureStack()
        isAccessibilityElement = true
        accessibilityTraits = .button
    }

    private func configureIcon() {
        iconView.contentMode = .scaleAspectFit
        iconView.tintColor = UIColor(Theme.colors.text)
        iconView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            iconView.widthAnchor.constraint(equalToConstant: 44),
            iconView.heightAnchor.constraint(equalToConstant: 44),
        ])
    }

    private func configureTitle() {
        titleLabel.font = .systemFont(ofSize: 13, weight: .medium)
        titleLabel.textColor = UIColor(Theme.colors.text)
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 2
    }

    private func configureStack() {
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = Theme.spacing.xs
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.addArrangedSubview(iconView)
        stack.addArrangedSubview(titleLabel)
        contentView.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: contentView.leadingAnchor, constant: Theme.spacing.xs),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: contentView.trailingAnchor, constant: -Theme.spacing.xs),
        ])
    }

    required init?(coder: NSCoder) {
        return nil
    }

    func configure(action: AttachmentPickerAction) {
        let configuration = UIImage.SymbolConfiguration(pointSize: 28, weight: .semibold)
        iconView.image = UIImage(systemName: action.systemImage, withConfiguration: configuration)
        titleLabel.text = action.title
        accessibilityLabel = action.title
        accessibilityIdentifier = action.accessibilityIdentifier ?? "attachmentPickerAction"
    }
}
