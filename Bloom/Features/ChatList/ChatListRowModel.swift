//
//  ChatListRowModel.swift
//  Bloom
//

import BloomCore
import Foundation

/// Everything one chat row draws, built only when chat data changes, never while scrolling.
struct ChatListRowModel: Equatable, Identifiable {
    enum Receipt: Equatable {
        case sending
        case sent
        case read
    }

    let chat: ChatResponse
    let chatID: Int
    let name: String
    let lastMessage: String
    let isVoiceMessage: Bool
    let draftText: String?
    let time: String
    let isMuted: Bool
    let isTyping: Bool
    let isRecording: Bool
    let unreadCount: Int
    let receipt: Receipt?
    let isPinned: Bool
    let showsPinIcon: Bool
    let avatarImage: String?
    let avatarThumbhash: String?
    let avatarID: String
    let avatarSeed: String

    var id: Int {
        chatID
    }

    var accessibilityDescription: String {
        var parts = [name]
        if isRecording {
            parts.append(String(localized: "Recording voice"))
        } else if isTyping {
            parts.append(String(localized: "typing"))
        } else if let draftText {
            parts.append(String(localized: "Draft:") + " " + draftText)
        } else {
            parts.append(lastMessage)
        }
        if !time.isEmpty {
            parts.append(time)
        }
        if isMuted {
            parts.append(String(localized: "Muted"))
        }
        if let receipt {
            switch receipt {
            case .sending: parts.append(String(localized: "Sending…"))
            case .sent: parts.append(String(localized: "Sent"))
            case .read: parts.append(String(localized: "Read"))
            }
        } else if unreadCount > 0 {
            parts.append(String(format: String(localized: "Unread: %lld"), Int64(unreadCount)))
        }
        if showsPinIcon {
            parts.append(String(localized: "Pinned"))
        }
        return parts.joined(separator: ", ")
    }
}
