//
//  ChatThreadOverlay.swift
//  Bloom
//

import BloomCore
import SwiftUI

/// The replies to one message, drawn by the feed's own list over the blurred chat behind it.
struct ChatThreadOverlay: View {
    let store: MessagesStore
    let accent: AppAccent
    let topInset: CGFloat
    let composerHeight: CGFloat
    let uploadProgress: [String: Double]
    let peerIsRecording: Bool
    let scroll: ChatScrollModel
    let onVoicePlayerVisibility: (Bool) -> Void
    let onVoiceMiniPlayerReady: (ChatVoiceMiniPlayerView) -> Void

    @Environment(ChatThreadModel.self) private var thread
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(KeyboardTracker.self) private var keyboard

    var body: some View {
        ZStack {
            if let parentID = thread.parentID {
                ChatThreadList(
                    store: store,
                    parentID: parentID,
                    accent: accent,
                    topInset: topInset,
                    composerHeight: composerHeight,
                    uploadProgress: uploadProgress,
                    peerIsRecording: peerIsRecording,
                    scroll: scroll,
                    keyboard: keyboard,
                    sources: thread.sources,
                    onReply: { store.beginReply($0) },
                    onClose: { thread.close() },
                    onVoicePlayerVisibility: onVoicePlayerVisibility,
                    onVoiceMiniPlayerReady: onVoiceMiniPlayerReady
                )
                .ignoresSafeArea()
                .transition(.identity)
            }
        }
        .allowsHitTesting(thread.parentID != nil)
        .animation(reduceMotion ? nil : .smooth(duration: 0.5), value: thread.parentID)
    }
}
