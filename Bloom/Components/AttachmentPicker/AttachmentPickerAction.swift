//
//  AttachmentPickerAction.swift
//  Bloom
//

import Foundation

/// An optional extra cell for a specific picker use case (for example, resetting an avatar).
struct AttachmentPickerAction: Identifiable {
    enum Kind {
        case symbol(String)
        case avatar(seed: String)
    }

    let id = UUID()
    let title: String
    let kind: Kind
    let accessibilityIdentifier: String?
    let action: () -> Void
}
