//
//  AvatarImageDecoderTests.swift
//  Bloom
//

@testable import Bloom
import Testing
import UIKit

@Suite("Avatar image decoding")
struct AvatarImageDecoderTests {
    @Test("Decodes JPEG avatars from other clients")
    func decodesJPEG() {
        let size = CGSize(width: 64, height: 64)
        let renderer = UIGraphicsImageRenderer(size: size)
        let image = renderer.image { context in
            UIColor.systemPink.setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
        let data = image.jpegData(compressionQuality: 0.8)
        let decoded = data.flatMap { AvatarImageDecoder.decode($0, maxPixelSize: 64) }
        #expect(decoded?.width == 64)
        #expect(decoded?.height == 64)
    }

    @Test("Decodes PNG avatars from other clients")
    func decodesPNG() {
        let size = CGSize(width: 32, height: 32)
        let renderer = UIGraphicsImageRenderer(size: size)
        let data = renderer.pngData { context in
            UIColor.systemTeal.setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
        let decoded = AvatarImageDecoder.decode(data, maxPixelSize: 32)
        #expect(decoded?.width == 32)
        #expect(decoded?.height == 32)
    }

    @Test("Still decodes WebP avatars")
    func decodesWebP() {
        let size = 16
        let rgba = [UInt8](repeating: 200, count: size * size * 4)
        guard let data = AvatarWebP.encode(rgba: rgba, width: size, height: size, quality: 0.8) else {
            Issue.record("WebP encode failed")
            return
        }
        let decoded = AvatarImageDecoder.decode(data, maxPixelSize: 16)
        #expect(decoded?.width == size)
        #expect(decoded?.height == size)
    }
}
