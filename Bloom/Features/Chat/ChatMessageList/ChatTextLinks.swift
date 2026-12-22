//
//  ChatTextLinks.swift
//  Bloom
//

import BloomCore
import SwiftUI
import UIKit

/// Finds web links and @mentions in message text and resolves taps to the attributed range.
enum ChatTextLinks {
    enum Target {
        case link(URL)
        case mention(String)
    }

    static let mentionAttribute = NSAttributedString.Key("bloom.mention")
    static let linkAttribute = NSAttributedString.Key("bloom.link")
    private static let mentionPattern = "(?<![a-z0-9_-])@([a-z][a-z0-9_-]{1,28}[a-z0-9])"

    static func apply(
        to text: NSMutableAttributedString,
        content: String,
        baseColor: UIColor,
        incoming: Bool
    ) {
        let full = NSRange(location: 0, length: text.length)
        text.addAttribute(.foregroundColor, value: baseColor, range: full)
        let linkColor = incoming ? UIColor(Theme.colors.blue) : baseColor
        for match in linkMatches(in: content) {
            let range = match.range
            guard let url = match.url, range.location != NSNotFound, NSMaxRange(range) <= text.length else {
                continue
            }
            text.addAttributes(
                [linkAttribute: url, .foregroundColor: linkColor, .underlineStyle: NSUnderlineStyle.single.rawValue],
                range: range
            )
        }
        let mentionFont = ChatBubbleLayout.rounded(
            size: ChatBubbleLayout.bodyFont.pointSize,
            weight: .semibold
        )
        for match in mentionMatches(in: content) {
            let range = match.range
            guard range.location != NSNotFound, NSMaxRange(range) <= text.length else { continue }
            text.addAttributes(
                [mentionAttribute: match.username, .foregroundColor: linkColor, .font: mentionFont],
                range: range
            )
        }
    }

    static func target(at point: CGPoint, in label: UILabel) -> Target? {
        guard let attributed = label.attributedText, attributed.length > 0 else { return nil }
        let storage = NSTextStorage(attributedString: attributed)
        let manager = NSLayoutManager()
        let container = NSTextContainer(size: label.bounds.size)
        container.lineFragmentPadding = 0
        container.maximumNumberOfLines = label.numberOfLines
        container.lineBreakMode = label.lineBreakMode
        manager.addTextContainer(container)
        storage.addLayoutManager(manager)
        let used = manager.usedRect(for: container)
        let originY = max(0, (label.bounds.height - used.height) / 2)
        let adjusted = CGPoint(x: point.x, y: point.y - originY)
        guard adjusted.x >= 0, adjusted.x <= used.width,
              adjusted.y >= 0, adjusted.y <= used.height
        else { return nil }
        let glyph = manager.glyphIndex(for: adjusted, in: container)
        let index = manager.characterIndexForGlyph(at: glyph)
        guard index < attributed.length else { return nil }
        if let username = attributed.attribute(mentionAttribute, at: index, effectiveRange: nil) as? String {
            return .mention(username)
        }
        if let url = attributed.attribute(linkAttribute, at: index, effectiveRange: nil) as? URL {
            return .link(url)
        }
        return nil
    }

    private static func linkMatches(in content: String) -> [NSTextCheckingResult] {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else {
            return []
        }
        let full = NSRange(location: 0, length: (content as NSString).length)
        return detector.matches(in: content, options: [], range: full).filter { result in
            guard let scheme = result.url?.scheme?.lowercased() else { return false }
            return scheme == "http" || scheme == "https"
        }
    }

    private static func mentionMatches(in content: String) -> [(range: NSRange, username: String)] {
        guard let regex = try? NSRegularExpression(pattern: mentionPattern) else { return [] }
        let full = NSRange(location: 0, length: (content as NSString).length)
        return regex.matches(in: content, options: [], range: full).compactMap { result in
            guard result.numberOfRanges > 1 else { return nil }
            let username = (content as NSString).substring(with: result.range(at: 1))
            guard UsernameRules.isValid(username) else { return nil }
            return (result.range(at: 0), username)
        }
    }
}
