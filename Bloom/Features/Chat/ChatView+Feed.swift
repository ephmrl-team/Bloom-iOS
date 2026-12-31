//
//  ChatView+Feed.swift
//  Bloom
//

import BloomCore
import SwiftUI

extension ChatView {
    func messages(_ store: MessagesStore) -> some View {
        feed(store)
            .overlay {
                ChatThreadOverlay(
                    store: store,
                    accent: accent,
                    topInset: topInset,
                    composerHeight: composerHeight,
                    uploadProgress: bloomManager.mediaUploadProgress,
                    peerIsRecording: store.peerIsRecording,
                    scroll: scroll,
                    onVoicePlayerVisibility: { visible in
                        withAnimation(reduceMotion ? nil : .smooth(duration: 0.235)) {
                            threadVoicePlayerVisible = visible
                        }
                    },
                    onVoiceMiniPlayerReady: { threadVoiceMiniPlayer = $0 }
                )
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                ChatComposerInset(scroll: scroll) { composerHeight = $0 }
                    .disabled(!store.hasMessages && (store.isLoading || store.loadFailed))
            }
            .ignoresSafeArea(.container, edges: .bottom)
    }

    func setMainVoiceVisible(_ visible: Bool) {
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.235)) {
            mainVoicePlayerVisible = visible
        }
    }

    @ViewBuilder
    func feed(_ store: MessagesStore) -> some View {
        if !store.hasMessages, store.isLoading {
            ChatMessagesSkeleton()
                .ignoresSafeArea()
        } else {
            ChatMessageCollectionView(
                store: store,
                accent: accent,
                clearGlass: clearGlass,
                topInset: topInset,
                composerHeight: composerHeight,
                uploadProgress: bloomManager.mediaUploadProgress,
                peerIsRecording: store.peerIsRecording,
                scroll: scroll,
                onVoicePlayerVisibility: setMainVoiceVisible,
                onVoiceMiniPlayerReady: { mainVoiceMiniPlayer = $0 }
            )
            .ignoresSafeArea()
            .accessibilityIdentifier("chatMessageList")
            .scrollEdgeEffectHidden(true, for: .all)
            // The chat behind a thread is blurred and darkened; no extra backdrop layer.
            .blur(radius: threadOpen ? 11 : 0)
            .opacity(threadOpen ? 0.5 : 1)
            .animation(reduceMotion ? nil : .smooth(duration: 0.5), value: threadOpen)
        }
    }
}
