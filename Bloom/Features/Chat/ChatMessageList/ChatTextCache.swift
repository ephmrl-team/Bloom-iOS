//
//  ChatTextCache.swift
//  Bloom
//

import BloomCore
import UIKit

/// Caches the final attributed message text, including links and mentions.
@MainActor
enum ChatTextCache {
    private static let cache = NSCache<NSString, NSAttributedString>()

    static func attributedText(item: MessageItem, color: UIColor, reservesTime: Bool) -> NSAttributedString {
        let key = cacheKey(item: item, color: color, reservesTime: reservesTime)
        if let cached = cache.object(forKey: key) {
            return cached
        }
        let text = NSMutableAttributedString(
            attributedString: ChatBubbleLayout.text(for: item, reservesTime: reservesTime)
        )
        ChatTextLinks.apply(to: text, content: item.content, baseColor: color, incoming: !item.me)
        if reservesTime {
            let contentLength = (item.content as NSString).length
            if contentLength < text.length {
                text.addAttribute(
                    .foregroundColor,
                    value: UIColor.clear,
                    range: NSRange(location: contentLength, length: text.length - contentLength)
                )
            }
        }
        let result = NSAttributedString(attributedString: text)
        cache.setObject(result, forKey: key)
        return result
    }

    static func prewarm(content: String) {
        _ = ChatTextParser.spans(for: content)
    }

    static func prewarm(item: MessageItem, color: UIColor, reservesTime: Bool) {
        _ = attributedText(item: item, color: color, reservesTime: reservesTime)
    }

    private static func cacheKey(item: MessageItem, color: UIColor, reservesTime: Bool) -> NSString {
        let resolved = color.resolvedColor(with: UITraitCollection.current)
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        resolved.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        let colorKey = "\(red),\(green),\(blue),\(alpha),\(UITraitCollection.current.userInterfaceStyle.rawValue)"
        return "\(item.me ? "m" : "i")|\(reservesTime ? "t" : "n")|\(item.date)|\(colorKey)|\(item.content)" as NSString
    }
}
