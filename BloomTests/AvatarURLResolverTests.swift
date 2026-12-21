//
//  AvatarURLResolverTests.swift
//  Bloom
//

@testable import Bloom
import Foundation
import Testing

@Suite("Avatar URL resolving")
struct AvatarURLResolverTests {
    @Test("Resolves a bare backend filename against the CDN root")
    func resolvesBareFilename() {
        let url = AvatarURLResolver.url(for: "abc123.webp")
        #expect(url?.absoluteString == "https://avatars.thebloom.pw/abc123.webp")
    }

    @Test("Keeps absolute URLs unchanged")
    func keepsAbsoluteURL() {
        let url = AvatarURLResolver.url(for: "https://example.com/a/avatar.webp")
        #expect(url?.absoluteString == "https://example.com/a/avatar.webp")
    }

    @Test("Ignores empty and mock identifiers")
    func ignoresEmptyAndMock() {
        #expect(AvatarURLResolver.url(for: nil) == nil)
        #expect(AvatarURLResolver.url(for: "  ") == nil)
        #expect(AvatarURLResolver.url(for: "mock://avatar/1") == nil)
    }
}
