//
//  AttachmentPermissionView.swift
//  Bloom
//

import SwiftUI
import UIKit

/// Shown when the user has denied or restricted photo-library access.
@MainActor
final class AttachmentPermissionView: UIView {
    private let messageLabel = UILabel()
    private let settingsButton = UIButton(type: .system)

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor(Theme.colors.secondaryBackground)
        messageLabel.text = String(localized: "Allow access to photos in Settings")
        messageLabel.font = .systemFont(ofSize: 15, weight: .medium)
        messageLabel.textColor = UIColor(Theme.colors.secondaryText)
        messageLabel.textAlignment = .center
        messageLabel.numberOfLines = 0
        settingsButton.setTitle(String(localized: "Open Settings"), for: .normal)
        settingsButton.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        settingsButton.addTarget(self, action: #selector(openSettings), for: .touchUpInside)
        let stack = UIStackView(arrangedSubviews: [messageLabel, settingsButton])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = Theme.spacing.md
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: Theme.spacing.lg),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -Theme.spacing.lg),
        ])
    }

    required init?(coder: NSCoder) {
        return nil
    }

    @objc private func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}
