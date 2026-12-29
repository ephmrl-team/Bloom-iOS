//
//  ChatVoiceCache.swift
//  Bloom
//

import BloomCore
import Foundation

/// Downloads voice attachments once into the caches directory and reuses the local copy.
enum ChatVoiceCache {
    static func localURL(for attachment: MediaAttachment, manager: BloomManager?) async -> URL? {
        let directory = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("VoiceMessages", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let safeID = attachment.id.replacingOccurrences(of: "/", with: "_")
        let ext = URL(fileURLWithPath: attachment.name).pathExtension
        let url = directory.appendingPathComponent("\(safeID).\(ext.isEmpty ? "ogg" : ext)")
        if FileManager.default.fileExists(atPath: url.path) {
            return url
        }
        guard let manager else { return nil }
        let result = await manager.downloadMedia(attachment, destinationPath: url.path)
        guard let path = result?.path, FileManager.default.fileExists(atPath: path) else {
            return nil
        }
        try? FileManager.default.setAttributes(
            [.protectionKey: FileProtectionType.complete],
            ofItemAtPath: path
        )
        return URL(fileURLWithPath: path)
    }
}
