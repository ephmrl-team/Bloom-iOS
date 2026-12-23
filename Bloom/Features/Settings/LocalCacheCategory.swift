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
    case caches
    case httpStorages
    case splashBoard
    case temporary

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
        case .caches:
            String(localized: "Cache")
        case .httpStorages:
            String(localized: "Network cache")
        case .splashBoard:
            String(localized: "System cache")
        case .temporary:
            String(localized: "Temporary files")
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
        case .caches:
            Theme.colors.blue
        case .httpStorages:
            Theme.colors.accentPurple
        case .splashBoard:
            Theme.colors.accentOrange
        case .temporary:
            Theme.colors.gray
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
        case .caches:
            .caches
        case .httpStorages:
            .httpStorages
        case .splashBoard:
            .splashBoard
        case .temporary:
            .cache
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
        case .caches:
            usage.caches
        case .httpStorages:
            usage.httpStorages
        case .splashBoard:
            usage.splashBoard
        case .temporary:
            usage.cache
        }
    }
}
