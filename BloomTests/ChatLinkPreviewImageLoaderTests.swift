//
//  ChatLinkPreviewImageLoaderTests.swift
//  Bloom
//

@testable import Bloom
import BloomCore
import Testing
import UIKit

struct ChatLinkPreviewImageLoaderTests {
    @MainActor
    @Test("Loads through a main-actor loader closure")
    func loadsThroughMainActorClosure() async {
        let attachment = MediaAttachment(
            id: "test-preview-image",
            kind: "image",
            name: "image.jpg",
            mimeType: "image/jpeg",
            size: 1,
            width: 1,
            height: 1,
            fileUrl: "",
            encryptedSize: 1,
            chunkSize: 0
        )
        let loader: @MainActor (MediaAttachment) async -> UIImage? = { attachment in
            await ChatLinkPreviewImageLoader.load(attachment: attachment, manager: nil)
        }

        let image = await ChatLinkPreviewImageLoader.image(for: attachment, loader: loader)

        #expect(image == nil)
    }
}
