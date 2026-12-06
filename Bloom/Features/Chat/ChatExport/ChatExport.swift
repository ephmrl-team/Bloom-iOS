//
//  ChatExport.swift
//  Bloom
//

import Foundation

/// Builds the plain-text copy of a chat and the file the share sheet hands out.
enum ChatExport {
    nonisolated static func text(title: String, messages: [MessageItem]) -> String {
        var lines = [
            String(localized: "Chat with \(title)"),
            String(localized: "Exported \(Date.now.formatted(date: .abbreviated, time: .shortened))"),
            "",
        ]
        for message in messages where !message.isTyping {
            let author = message.me ? String(localized: "You") : title
            let time = message.sentAt.formatted(date: .numeric, time: .shortened)
            lines.append("[\(time)] \(author): \(message.content)")
        }
        return lines.joined(separator: "\n")
    }

    nonisolated static func file(title: String, messages: [MessageItem]) throws -> URL {
        let name = title
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
        let fallback = String(localized: "Chat")
        let file = FileManager.default.temporaryDirectory
            .appendingPathComponent("Bloom \(name.isEmpty ? fallback : name).txt")
        try text(title: title, messages: messages).write(to: file, atomically: true, encoding: .utf8)
        return file
    }
}
