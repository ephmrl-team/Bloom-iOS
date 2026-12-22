//
//  AttachmentActionCell.swift
//  Bloom
//

import Blobs
import SwiftUI
import UIKit

/// Flat square action tile used for the camera-adjacent use-case actions (such as avatar reset).
@MainActor
final class AttachmentActionCell: UICollectionViewCell {
    static let reuseIdentifier = "AttachmentActionCell"

    private let avatarHosting: UIHostingController<AttachmentAvatarTile>
    private let iconView = UIImageView()
    private let titleLabel = UILabel()
    private let stack = UIStackView()
    private var stackCenterY: NSLayoutConstraint?
    private var stackBottom: NSLayoutConstraint?

    override init(frame: CGRect) {
        avatarHosting = UIHostingController(rootView: AttachmentAvatarTile(seed: nil))
        super.init(frame: frame)
        contentView.backgroundColor = UIColor(Theme.colors.secondaryBackground)
        contentView.clipsToBounds = true
        configureAvatar()
        configureIcon()
        configureTitle()
        configureStack()
        isAccessibilityElement = true
        accessibilityTraits = .button
    }

    private func configureAvatar() {
        avatarHosting.view.backgroundColor = .clear
        avatarHosting.view.isUserInteractionEnabled = false
        avatarHosting.safeAreaRegions = []
        avatarHosting.view.isHidden = true
        avatarHosting.view.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(avatarHosting.view)
        NSLayoutConstraint.activate([
            avatarHosting.view.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            avatarHosting.view.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            avatarHosting.view.topAnchor.constraint(equalTo: contentView.topAnchor),
            avatarHosting.view.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
        ])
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
        titleLabel.font = .rounded(size: 13, weight: .medium)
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
        stackCenterY = stack.centerYAnchor.constraint(equalTo: contentView.centerYAnchor)
        stackBottom = stack.bottomAnchor.constraint(
            equalTo: contentView.bottomAnchor,
            constant: -Theme.spacing.sm
        )
        stackCenterY?.isActive = true
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            stack.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: Theme.spacing.xs),
            stack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -Theme.spacing.xs),
        ])
    }

    required init?(coder: NSCoder) {
        return nil
    }

    func configure(action: AttachmentPickerAction) {
        titleLabel.text = action.title
        accessibilityLabel = action.title
        accessibilityIdentifier = action.accessibilityIdentifier ?? "attachmentPickerAction"
        switch action.kind {
        case let .symbol(name):
            applySymbolLayout(name)
        case let .avatar(seed):
            applyAvatarLayout(seed: seed)
        }
    }

    private func applySymbolLayout(_ name: String) {
        avatarHosting.rootView = AttachmentAvatarTile(seed: nil)
        avatarHosting.view.isHidden = true
        iconView.isHidden = false
        let configuration = UIImage.SymbolConfiguration(pointSize: 28, weight: .semibold)
        iconView.image = UIImage(systemName: name, withConfiguration: configuration)
        titleLabel.textColor = UIColor(Theme.colors.text)
        setBottomLayout(false)
    }

    private func applyAvatarLayout(seed: String) {
        iconView.isHidden = true
        iconView.image = nil
        avatarHosting.rootView = AttachmentAvatarTile(seed: seed)
        avatarHosting.view.isHidden = false
        let spec = BlobSpec(seed: seed, config: BlobConfig(container: .rectangle))
        titleLabel.textColor = Self.contrastColor(for: spec)
        setBottomLayout(true)
    }

    private func setBottomLayout(_ isBottom: Bool) {
        stackCenterY?.isActive = !isBottom
        stackBottom?.isActive = isBottom
    }

    private static func contrastColor(for spec: BlobSpec) -> UIColor {
        let base = BlobColorMath.oklchToSRGB(l: spec.preset.bgL, c: spec.preset.bgC, hDeg: Double(spec.hue))
        let luminance = 0.2126 * linear(base.r) + 0.7152 * linear(base.g) + 0.0722 * linear(base.b)
        return luminance > 0.179 ? UIColor(Theme.colors.black) : UIColor(Theme.colors.white)
    }

    private static func linear(_ channel: Double) -> Double {
        channel <= 0.04045 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
    }
}
