//
//  ChatComposerInset.swift
//  Bloom
//

import SwiftUI

/// Keeps the messages in place while the chat menu holds the keyboard's room in the content.
struct ChatMessageKeyboardHold: View {
    @Environment(KeyboardTracker.self) private var keyboard

    var body: some View {
        Color.clear
            .frame(height: keyboard.frozenMessageBottomPadding)
    }
}

/// Owns the per-frame keyboard geometry so the composer's own body stays out of it.
struct ChatComposerInset: View {
    @Environment(KeyboardTracker.self) private var keyboard

    var body: some View {
        ChatFooterView()
            .padding(.horizontal, KeyboardTracker.padding(for: keyboard.progress))
            .padding(.top, Theme.spacing.md)
            .padding(.bottom, KeyboardTracker.bottomInset(for: keyboard.progress))
    }
}
