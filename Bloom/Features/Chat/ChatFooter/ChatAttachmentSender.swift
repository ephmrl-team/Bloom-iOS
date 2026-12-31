//
//  ChatAttachmentSender.swift
//  Bloom
//

import BloomCore
import Photos
import UIKit

/// Uploads picked photos and videos into the current chat as attachment messages.
@MainActor
enum ChatAttachmentSender {
    static func send(assets: [PHAsset], store: MessagesStore, manager: BloomManager) {
        guard !assets.isEmpty else { return }
        Task { @MainActor in
            for asset in assets {
                guard let prepared = await ChatAttachmentExtractor.prepare(asset: asset) else { continue }
                await upload(prepared, store: store, manager: manager)
            }
        }
    }

    static func send(cameraImage: UIImage, store: MessagesStore, manager: BloomManager) {
        Task { @MainActor in
            guard let prepared = ChatAttachmentExtractor.prepare(cameraImage: cameraImage) else { return }
            await upload(prepared, store: store, manager: manager)
        }
    }

    private static func upload(
        _ prepared: ChatAttachmentExtractor.Prepared,
        store: MessagesStore,
        manager: BloomManager
    ) async {
        defer { try? FileManager.default.removeItem(at: prepared.fileURL) }
        let placeholder = makePlaceholder(prepared)
        guard let pendingID = store.beginAttachmentUpload(placeholder) else { return }
        ChatLinkPreviewImageLoader.store(prepared.preview, for: placeholder.id)
        guard let attachment = await manager.uploadMedia(
            makeInput(prepared),
            progressID: placeholder.id
        ) else {
            store.removePendingAttachment(id: pendingID)
            return
        }
        ChatLinkPreviewImageLoader.store(prepared.preview, for: attachment.id)
        await store.completeAttachmentUpload(pendingID: pendingID, attachment: attachment)
    }

    private static func makePlaceholder(
        _ prepared: ChatAttachmentExtractor.Prepared
    ) -> MediaAttachment {
        MediaAttachment(
            id: "local-\(UUID().uuidString)",
            kind: prepared.kind,
            name: prepared.name,
            mimeType: prepared.mimeType,
            size: prepared.size,
            width: prepared.width,
            height: prepared.height,
            durationMs: prepared.durationMs,
            thumbhash: prepared.thumbhash,
            waveform: nil,
            fileUrl: "",
            encryptedSize: 0,
            chunkSize: 0
        )
    }

    private static func makeInput(
        _ prepared: ChatAttachmentExtractor.Prepared
    ) -> MediaUploadInput {
        MediaUploadInput(
            path: prepared.fileURL.path,
            name: prepared.name,
            mimeType: prepared.mimeType,
            kind: prepared.kind,
            width: prepared.width,
            height: prepared.height,
            durationMs: prepared.durationMs,
            thumbhash: prepared.thumbhash
        )
    }
}
