//
//  AttachmentPickerAction.swift
//  Bloom
//

import Foundation

/// An optional extra cell for a specific picker use case (for example, resetting an avatar).
struct AttachmentPickerAction: Identifiable {
    let id = UUID()
    let title: String
    let systemImage: String
    let accessibilityIdentifier: String?
    let action: () -> Void
}
