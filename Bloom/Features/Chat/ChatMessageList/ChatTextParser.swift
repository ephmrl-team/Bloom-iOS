//
//  ChatTextParser.swift
//  Bloom
//

import BloomCore
import Foundation

/// Parses web links and @mentions once per message and caches the spans.
nonisolated enum ChatTextParser {
    struct Span: Sendable {
        enum Value: Sendable {
            case link(URL)
            case mention(String)
        }

        let range: NSRange
        let value: Value
    }

    private static let mentionPattern = "(?<![a-z0-9_-])@([a-z][a-z0-9_-]{1,28}[a-z0-9])"
    private nonisolated(unsafe) static let cache = NSCache<NSString, Box>()

    private final class Box: @unchecked Sendable {
        let spans: [Span]

        init(_ spans: [Span]) {
            self.spans = spans
        }
    }

    static func spans(for content: String) -> [Span] {
        guard content.contains("://") || content.contains("www.") || content.contains("@") else {
            return []
        }
        let key = content as NSString
        if let cached = cache.object(forKey: key) {
            return cached.spans
        }
        let parsed = parse(content)
        cache.setObject(Box(parsed), forKey: key)
        return parsed
    }

    private static func parse(_ content: String) -> [Span] {
        var spans: [Span] = []
        if content.contains("://") || content.contains("www."), let detector = try? NSDataDetector(
            types: NSTextCheckingResult.CheckingType.link.rawValue
        ) {
            let full = NSRange(location: 0, length: (content as NSString).length)
            for result in detector.matches(in: content, options: [], range: full) {
                guard let url = result.url, let scheme = url.scheme?.lowercased(),
                      scheme == "http" || scheme == "https"
                else { continue }
                spans.append(Span(range: result.range, value: .link(url)))
            }
        }
        if content.contains("@"), let regex = try? NSRegularExpression(pattern: mentionPattern) {
            let full = NSRange(location: 0, length: (content as NSString).length)
            for result in regex.matches(in: content, options: [], range: full) where result.numberOfRanges > 1 {
                let username = (content as NSString).substring(with: result.range(at: 1))
                guard !username.contains("--") else { continue }
                spans.append(Span(range: result.range(at: 0), value: .mention(username)))
            }
        }
        return spans
    }
}
