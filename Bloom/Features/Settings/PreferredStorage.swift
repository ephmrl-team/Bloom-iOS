//
//  PreferredStorage.swift
//  Bloom
//

import SwiftUI

/// Which storage size the main Settings row displays first. It does not move data between storages.
enum PreferredStorage: String, CaseIterable, Identifiable {
    case cloud
    case local

    static let storageKey = "preferredStorage"

    var id: String {
        rawValue
    }

    var title: LocalizedStringKey {
        switch self {
        case .cloud: "Cloud"
        case .local: "Local"
        }
    }
}
