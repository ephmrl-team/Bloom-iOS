//
//  ChatTextParserTests.swift
//  Bloom
//

@testable import Bloom
import Testing

struct ChatTextParserTests {
    @Test func parsesLinksAndMentionsAndSkipsPlainText() {
        #expect(ChatTextParser.spans(for: "just text").isEmpty)

        let spans = ChatTextParser.spans(for: "hi @alice https://example.com")
        #expect(spans.count == 2)
        #expect(spans.contains { span in
            if case let .link(url) = span.value {
                return url.absoluteString == "https://example.com"
            }
            return false
        })
        #expect(spans.contains { span in
            if case let .mention(username) = span.value {
                return username == "alice"
            }
            return false
        })
    }

    @Test func rejectsDoubleHyphenMention() {
        #expect(ChatTextParser.spans(for: "@a--b").isEmpty)
    }
}
