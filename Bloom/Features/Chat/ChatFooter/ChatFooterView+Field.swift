//
//  ChatFooterView+Field.swift
//  Bloom
//

import SwiftUI

extension ChatFooterView {
    var acceptsTextInput: Bool {
        !isExpanded && !isRecordingLocked && !hasPendingRecording
    }

    var field: some View {
        let showsText = acceptsTextInput
        return ZStack(alignment: .leading) {
            // Keep the field mounted and focused while recording so the keyboard stays up.
            ChatFooterTextView(focused: $focused, text: animatedText, isHidden: !showsText)
            if isExpanded {
                ChatFooterVoiceView(
                    recorder: recorder,
                    isRecordingLocked: isRecordingLocked,
                    onStop: stopRecording
                )
            } else if hasPendingRecording {
                ChatFooterRecordingView(
                    recorder: recorder,
                    isSending: isSendingRecording || recorder.isEncoding
                )
            }
        }
        .frame(maxWidth: .infinity, minHeight: Theme.composer.controlSize, alignment: .leading)
    }

    /// The field grows by a line at a time; animate the composer's height with it.
    var animatedText: Binding<String> {
        Binding(
            get: { text },
            set: { value in
                guard acceptsTextInput else { return }
                withAnimation(.smooth(duration: 0.2)) {
                    text = value
                }
            }
        )
    }
}
