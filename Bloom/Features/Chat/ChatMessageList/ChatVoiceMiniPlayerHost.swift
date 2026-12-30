//
//  ChatVoiceMiniPlayerHost.swift
//  Bloom
//

import SwiftUI

/// Places the controller's voice mini player above the top blur.
struct ChatVoiceMiniPlayerHost: UIViewRepresentable {
    let main: ChatVoiceMiniPlayerView?
    let thread: ChatVoiceMiniPlayerView?
    let mainVisible: Bool
    let threadVisible: Bool

    func makeUIView(context: Context) -> ChatVoiceMiniPlayerContainerView {
        ChatVoiceMiniPlayerContainerView()
    }

    func updateUIView(_ container: ChatVoiceMiniPlayerContainerView, context: Context) {
        let active = threadVisible ? thread : (mainVisible ? main : nil)
        container.setActive(active)
    }
}

final class ChatVoiceMiniPlayerContainerView: UIView {
    private weak var current: ChatVoiceMiniPlayerView?

    override var intrinsicContentSize: CGSize {
        CGSize(width: UIView.noIntrinsicMetric, height: ChatVoiceMiniPlayerView.height)
    }

    func setActive(_ player: ChatVoiceMiniPlayerView?) {
        guard let player, player !== current else { return }
        current?.removeFromSuperview()
        current = player
        player.translatesAutoresizingMaskIntoConstraints = true
        player.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        player.frame = bounds
        addSubview(player)
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        current?.frame = bounds
    }

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        guard let current else { return false }
        return current.point(inside: convert(point, to: current), with: event)
    }
}

/// Shows the active voice player above the top blur, under the toolbar.
struct ChatVoiceMiniPlayerOverlay: View {
    let main: ChatVoiceMiniPlayerView?
    let thread: ChatVoiceMiniPlayerView?
    let mainVisible: Bool
    let threadVisible: Bool

    var body: some View {
        ChatVoiceMiniPlayerHost(
            main: main,
            thread: thread,
            mainVisible: mainVisible,
            threadVisible: threadVisible
        )
        .frame(height: ChatVoiceMiniPlayerView.height)
        .allowsHitTesting(mainVisible || threadVisible)
    }
}
