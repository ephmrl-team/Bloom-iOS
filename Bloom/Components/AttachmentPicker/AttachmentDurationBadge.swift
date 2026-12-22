//
//  AttachmentDurationBadge.swift
//  Bloom
//

import SwiftUI
import UIKit

/// Bottom-right duration pill shown on video thumbnails.
@MainActor
final class AttachmentDurationBadge: UIView {
    private let label = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor(Theme.colors.black).withAlphaComponent(0.6)
        isUserInteractionEnabled = false
        label.font = .rounded(size: 12, weight: .semibold)
        label.textColor = UIColor(Theme.colors.white)
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Theme.spacing.micro),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Theme.spacing.micro),
            label.topAnchor.constraint(equalTo: topAnchor, constant: Theme.spacing.xxs),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -Theme.spacing.xxs),
        ])
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.cornerRadius = bounds.height * 0.5
        layer.cornerCurve = .continuous
    }

    func configure(duration: TimeInterval?) {
        guard let duration, duration > 0 else {
            isHidden = true
            label.text = nil
            return
        }
        isHidden = false
        label.text = Self.text(for: duration)
    }

    private static func text(for duration: TimeInterval) -> String {
        let total = max(Int(duration.rounded()), 0)
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%d:%02d", minutes, seconds)
    }
}
