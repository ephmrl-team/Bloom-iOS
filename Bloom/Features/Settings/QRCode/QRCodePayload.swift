//
//  QRCodePayload.swift
//  Bloom
//

import Foundation

/// Builds and parses the Bloom profile QR payload.
enum QRCodePayload {
    private static let host = "thebloom.pw/"
    private static let legacyPrefix = "bloom://user"

    static func make(for username: String) -> String {
        "https://thebloom.pw/@\(username)"
    }

    static func username(from value: String) -> String? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let candidate: Substring
        if trimmed.hasPrefix("@") {
            candidate = trimmed.dropFirst()
        } else if let equals = trimmed.firstIndex(of: "="),
                  hasPrefixIgnoringCase(trimmed[..<equals], legacyPrefix)
        {
            candidate = trimmed[trimmed.index(after: equals)...]
        } else if let path = hostPath(in: trimmed) {
            candidate = path
        } else {
            return nil
        }
        return validated(candidate)
    }

    private static func hostPath(in value: String) -> Substring? {
        guard let schemeEnd = value.firstIndex(of: ":") else { return nil }
        let scheme = value[..<schemeEnd]
        guard scheme.caseInsensitiveCompare("https") == .orderedSame
            || scheme.caseInsensitiveCompare("http") == .orderedSame
        else { return nil }
        var rest = value[value.index(after: schemeEnd)...]
        guard rest.hasPrefix("//") else { return nil }
        rest = rest.dropFirst(2)
        guard hasPrefixIgnoringCase(rest, host) else { return nil }
        return rest.dropFirst(host.count)
    }

    private static func validated(_ raw: Substring) -> String? {
        var candidate = raw
        while candidate.first == "/" || candidate.first == "@" {
            candidate = candidate.dropFirst()
        }
        guard !candidate.isEmpty, candidate.utf8.count <= 64 else { return nil }
        for scalar in candidate.unicodeScalars {
            if scalar.properties.isWhitespace || scalar == "/" || scalar == "@" {
                return nil
            }
        }
        return String(candidate)
    }

    private static func hasPrefixIgnoringCase(_ value: Substring, _ prefix: String) -> Bool {
        value.utf8.starts(with: prefix.utf8) { lhs, rhs in
            lhs == rhs || (lhs | 0x20) == (rhs | 0x20)
        }
    }
}
