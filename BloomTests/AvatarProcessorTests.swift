//
//  AvatarProcessorTests.swift
//  Bloom
//

@testable import Bloom
import Testing
import UIKit

@Suite("Avatar processing")
struct AvatarProcessorTests {
    @Test("Processes a rotated camera image into a square WebP")
    func processesRotatedCameraImage() {
        let size = CGSize(width: 80, height: 40)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        let image = renderer.image { context in
            UIColor.systemPink.setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
        guard let cgImage = image.cgImage else {
            Issue.record("Missing CGImage")
            return
        }
        let rotated = UIImage(cgImage: cgImage, scale: 1, orientation: .right)
        guard let processed = AvatarProcessor.process(cameraImage: rotated) else {
            Issue.record("Avatar processing failed")
            return
        }
        let decoded = AvatarImageDecoder.decode(processed.data, maxPixelSize: 1024)
        #expect(decoded?.width == 40)
        #expect(decoded?.height == 40)
        #expect(!processed.thumbhash.isEmpty)
    }
}
