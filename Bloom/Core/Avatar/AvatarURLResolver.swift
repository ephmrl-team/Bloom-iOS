//
//  AvatarURLResolver.swift
//  Bloom
//

import Foundation

/// Resolves the avatar value stored in `User.avatar` to an absolute URL.
/// The backend currently returns a bare content-addressed filename; the CDN base is supplied
/// through the `AvatarCDNBaseURL` Info.plist key until the API exposes it.
nonisolated enum AvatarURLResolver {
    private static let cdnBaseKey = "AvatarCDNBaseURL"

    static func url(for identifier: String?) -> URL? {
        guard let trimmed = identifier?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty, !trimmed.hasPrefix("mock://")
        else {
            return nil
        }
        if let url = URL(string: trimmed), let scheme = url.scheme?.lowercased(),
           scheme == "http" || scheme == "https"
        {
            return url
        }
        guard let base = cdnBase else { return nil }
        let path = normalizedPath(trimmed)
        return URL(string: base.trimmingCharacters(in: CharacterSet(charactersIn: "/")) + "/" + path)
    }

    static func cacheKey(for identifier: String) -> String {
        url(for: identifier)?.absoluteString ?? identifier
    }

    private static var cdnBase: String? {
        guard let value = Bundle.main.object(forInfoDictionaryKey: cdnBaseKey) as? String else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private static func normalizedPath(_ identifier: String) -> String {
        var path = identifier.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if !path.hasPrefix("avatars/") {
            path = "avatars/" + path
        }
        return path
    }
}
