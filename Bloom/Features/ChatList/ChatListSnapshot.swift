//
//  ChatListSnapshot.swift
//  Bloom
//

import BloomCore
import CoreGraphics

/// The SwiftUI-owned inputs of the UIKit chat list.
struct ChatListSnapshot: Equatable {
    let chats: [ChatResponse]
    let typingChatIDs: Set<Int>
    let recordingChatIDs: Set<Int>
    let currentUserID: String
    let activeChatID: Int?
    let pendingMessage: MessageItem?
    let drafts: [Int: String]
    let accent: AppAccent
    let previewWidth: CGFloat
    let reduceMotion: Bool
}
