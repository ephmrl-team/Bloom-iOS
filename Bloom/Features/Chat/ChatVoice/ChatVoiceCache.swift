//
//  ChatVoiceCache.swift
//  Bloom
//

import BloomCore
import Foundation

/// Downloads voice attachments once into the caches directory and reuses the local copy.
enum ChatVoiceCache {
    /// Returns the local file without touching the network or showing a loading state.
    static func cachedURL(for attachment: MediaAttachment) -> URL? {
        let url = fileURL(for: attachment)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    static func localURL(for attachment: MediaAttachment, manager: BloomManager?) async -> URL? {
        let directory = directoryURL()
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = fileURL(for: attachment)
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

    private static func directoryURL() -> URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("VoiceMessages", isDirectory: true)
    }

    private static func fileURL(for attachment: MediaAttachment) -> URL {
        let safeID = attachment.id.replacingOccurrences(of: "/", with: "_")
        let ext = URL(fileURLWithPath: attachment.name).pathExtension
        return directoryURL().appendingPathComponent("\(safeID).\(ext.isEmpty ? "ogg" : ext)")
    }
}
