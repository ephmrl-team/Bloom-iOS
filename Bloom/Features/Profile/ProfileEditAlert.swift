//
//  ProfileEditAlert.swift
//  Bloom
//

import BloomCore
import SwiftUI

enum ProfileEditAlert: Identifiable {
    case invalidUsername(UsernameRules.ValidationError)
    case saveFailed
    case avatarFailed

    var id: String {
        switch self {
        case let .invalidUsername(error): "invalid-\(error.rawValue)"
        case .saveFailed: "saveFailed"
        case .avatarFailed: "avatarFailed"
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .invalidUsername: "Invalid username"
        case .saveFailed: "Could not save the profile."
        case .avatarFailed: "Could not update avatar."
        }
    }

    var message: String? {
        switch self {
        case let .invalidUsername(error): error.message
        case .saveFailed, .avatarFailed: nil
        }
    }
}
