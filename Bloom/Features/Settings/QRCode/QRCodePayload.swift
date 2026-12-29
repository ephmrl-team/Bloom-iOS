//
//  QRCodePayload.swift
//  Bloom
//

import Foundation

/// Builds and parses the Bloom profile QR payload.
enum QRCodePayload {
    static func make(for username: String) -> String {
        "https://thebloom.pw/@\(username)"
    }

    static func username(from value: String) -> String? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        var candidate = trimmed
        if trimmed.range(of: "bloom://user", options: .caseInsensitive) != nil {
            guard let equals = trimmed.firstIndex(of: "=") else { return nil }
            candidate = String(trimmed[trimmed.index(after: equals)...])
        } else if let range = trimmed.range(of: "https://thebloom.pw/", options: .caseInsensitive)
            ?? trimmed.range(of: "http://thebloom.pw/", options: .caseInsensitive)
        {
            candidate = String(trimmed[range.upperBound...])
        }
        candidate = candidate.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if candidate.hasPrefix("@") {
            candidate.removeFirst()
        }
        guard !candidate.isEmpty, candidate.count <= 64,
              !candidate.contains(where: { $0.isWhitespace || $0 == "/" })
        else { return nil }
        return candidate
    }
}
