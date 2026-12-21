//
//  LocalCacheCategory.swift
//  Bloom
//

import BloomCore
import SwiftUI

/// The local cache categories shown in the dot matrix and the category list.
enum LocalCacheCategory: Int, CaseIterable, Identifiable {
    case chats
    case documents
    case photos
    case videos

    var id: Int {
        rawValue
    }

    var title: String {
        switch self {
        case .chats:
            String(localized: "Chats")
        case .documents:
            String(localized: "Documents")
        case .photos:
            String(localized: "Photos")
        case .videos:
            String(localized: "Videos")
        }
    }

    var color: Color {
        switch self {
        case .chats:
            Theme.colors.primary
        case .documents:
            Theme.colors.yellow
        case .photos:
            Theme.colors.red
        case .videos:
            Theme.colors.accentGreen
        }
    }

    var bucket: StorageBucket {
        switch self {
        case .chats:
            .chats
        case .documents:
            .documents
        case .photos:
            .photos
        case .videos:
            .videos
        }
    }

    func bytes(in usage: StorageUsage) -> Int64 {
        switch self {
        case .chats:
            usage.chats
        case .documents:
            usage.documents
        case .photos:
            usage.photos
        case .videos:
            usage.videos
        }
    }
}
