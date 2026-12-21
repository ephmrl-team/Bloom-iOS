//
//  SettingsColoredIcon.swift
//  Bloom
//

import SwiftUI
import UIKit

/// Full-color settings badges ship as WebP resources because asset catalogs ignore WebP.
struct SettingsColoredIcon: View {
    enum Kind: String {
        case profile = "settings.profile"
        case keys = "settings.keys"
        case recovery = "settings.recovery"
        case notifications = "settings.notifications"
        case appearance = "settings.appearance"
        case language = "settings.language"
        case storage = "settings.storage"
        case cloud = "settings.cloud"
        case server = "settings.server"
    }

    let kind: Kind

    @MainActor private static var cache: [Kind: UIImage] = [:]

    var body: some View {
        Group {
            if let image = Self.image(for: kind) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
            } else {
                Color.clear
            }
        }
        .frame(width: SettingsLayout.badgeSize, height: SettingsLayout.badgeSize)
        .clipShape(RoundedRectangle(cornerRadius: SettingsLayout.badgeRadius, style: .continuous))
        .accessibilityHidden(true)
    }

    private static func image(for kind: Kind) -> UIImage? {
        if let cached = cache[kind] {
            return cached
        }
        guard let url = Bundle.main.url(forResource: kind.rawValue, withExtension: "webp"),
              let data = try? Data(contentsOf: url),
              let image = UIImage(data: data)
        else { return nil }
        cache[kind] = image
        return image
    }
}
