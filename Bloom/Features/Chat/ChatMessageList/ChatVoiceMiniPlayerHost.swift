//
//  ChatVoiceMiniPlayerHost.swift
//  Bloom
//

import SwiftUI

/// Places the controller's voice mini player above the top blur.
struct ChatVoiceMiniPlayerHost: UIViewRepresentable {
    let player: ChatVoiceMiniPlayerView

    func makeUIView(context: Context) -> ChatVoiceMiniPlayerView {
        player
    }

    func updateUIView(_ uiView: ChatVoiceMiniPlayerView, context: Context) {}
}

/// Shows the active voice player above the top blur, under the toolbar.
struct ChatVoiceMiniPlayerOverlay: View {
    let main: ChatVoiceMiniPlayerView?
    let thread: ChatVoiceMiniPlayerView?
    let mainVisible: Bool
    let threadVisible: Bool

    var body: some View {
        if let player = threadVisible ? thread : (mainVisible ? main : nil) {
            ChatVoiceMiniPlayerHost(player: player)
                .frame(height: ChatVoiceMiniPlayerView.height)
        }
    }
}
