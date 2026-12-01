//
//  MnemonicPhrase.swift
//  Bloom
//

import Bip39
import Foundation

/// Validation for the 12-word login phrase.
enum MnemonicPhrase {
    enum ConversionError: LocalizedError {
        case invalidPhrase
        case invalidKey

        var errorDescription: String? {
            switch self {
            case .invalidPhrase: return "The recovery phrase is invalid."
            case .invalidKey: return "The recovery key is invalid."
            }
        }
    }

    static let wordCount = 12

    /// Trims and lowercases every word. The Bip39 word list compares exact
    /// strings, so the normalisation has to happen before validation.
    static func normalize(_ words: [String]) -> [String] {
        words.map {
            $0.precomposedStringWithCompatibilityMapping
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased()
        }
    }

    /// Splits pasted text on any whitespace run.
    static func words(from text: String) -> [String] {
        text.split(whereSeparator: \.isWhitespace).map(String.init)
    }

    static func isValid(_ words: [String]) -> Bool {
        let normalized = normalize(words)
        guard normalized.count == wordCount, !normalized.contains(where: \.isEmpty) else {
            return false
        }
        return Mnemonic.isValid(phrase: normalized)
    }

    static func phrase(from words: [String]) -> String {
        normalize(words).joined(separator: " ")
    }

    static func rawKey(from phrase: String) throws -> String {
        let trimmed = phrase.trimmingCharacters(in: .whitespacesAndNewlines)

        if !trimmed.contains(where: \.isWhitespace) {
            let key = trimmed.lowercased()
            guard key.count.isMultiple(of: 2), key.allSatisfy(\.isHexDigit) else {
                throw ConversionError.invalidKey
            }
            return key
        }

        let normalized = normalize(words(from: trimmed))
        guard isValid(normalized) else {
            throw ConversionError.invalidPhrase
        }

        let mnemonic = try Mnemonic(mnemonic: normalized)
        return mnemonic.entropy.map { String(format: "%02x", $0) }.joined()
    }

    static func phrase(fromRawKey rawKey: String) throws -> String {
        let trimmed = rawKey.trimmingCharacters(in: .whitespacesAndNewlines)

        if trimmed.contains(where: \.isWhitespace) {
            return phrase(from: words(from: trimmed))
        }

        let key = trimmed.lowercased()
        guard key.count.isMultiple(of: 2), key.allSatisfy(\.isHexDigit) else {
            throw ConversionError.invalidKey
        }

        let entropy = key.hexToBytes()
        guard !entropy.isEmpty else {
            throw ConversionError.invalidKey
        }

        let mnemonic = try Mnemonic(entropy: entropy)
        return mnemonic.mnemonic().joined(separator: " ")
    }
}
