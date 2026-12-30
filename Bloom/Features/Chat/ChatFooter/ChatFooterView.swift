//
//  ChatFooterView.swift
//  Bloom
//
//  Created by Аскольд on 12.08.2026.
//

import BloomCore
import Foundation
import SwiftUI

struct ChatFooterView: View {
    /// One height for the bar and the send circle: the glass morph needs both to line up.
    private static let controlSize = Theme.composer.controlSize

    let scroll: ChatScrollModel

    @State private var text: String = ""
    @State var inputBarHeight: CGFloat = Self.controlSize
    @State var isRecordingLocked: Bool = false
    @State var recorder = AudioRecorderManager()
    @State var typingTask: Task<Void, Never>?
    @State var isSendingRecording = false
    @State private var draftSaver: DraftAutosaver?

    @FocusState var focused: Bool
    @Namespace private var inputNS
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(KeyboardTracker.self) private var keyboard
    @Environment(MessagesStore.self) var store
    @Environment(BloomManager.self) var bloomManager
    @AppStorage(ClearGlassSetting.storageKey) private var clearGlass = false

    private var isExpanded: Bool {
        inputBarHeight > Self.controlSize
    }

    private var isVoiceMode: Bool {
        isRecordingLocked || (isExpanded && !hasText)
    }

    private var hasPendingRecording: Bool {
        !isRecordingLocked && !recorder.isRecording && !isSendingRecording && recorder.recordingURL != nil
    }

    private var inputShape: RoundedRectangle {
        RoundedRectangle(
            cornerRadius: isVoiceMode ? Theme.radius.xxl : Theme.radius.composer,
            style: .continuous
        )
    }

    var hasText: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var previews: ChatComposerPreviews.State {
        ChatComposerPreviews.State(
            replyTarget: store.replyTarget,
            linkState: bloomManager.linkPreviewState(chatID: store.chatID),
            text: text,
            externalReply: isVoiceMode || hasPendingRecording
        )
    }

    private var previewAnimation: Animation {
        reduceMotion ? .smooth(duration: 0.2) : ChatScrollButton.morph
    }

    private var replyPreviewAnimation: Animation {
        .smooth(duration: 0.235)
    }

    var body: some View {
        GlassEffectContainer(spacing: Theme.spacing.lg) {
            HStack(alignment: .bottom, spacing: Theme.spacing.md) {
                if !isExpanded {
                    ChatFooterPlusButton(
                        namespace: inputNS,
                        isDelete: hasPendingRecording,
                        action: {
                            if hasPendingRecording, !isSendingRecording, !recorder.isEncoding {
                                deleteRecording()
                            }
                        }
                    )
                    .transition(.opacity)
                }
                VStack(alignment: .leading, spacing: Theme.spacing.md) {
                    if previews.hasSeparate {
                        ChatComposerPreviews(
                            state: previews,
                            namespace: inputNS,
                            isInline: false,
                            onCancelReply: { store.cancelReply() }
                        )
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    input
                }
            }
            .overlay(alignment: .topTrailing) {
                ChatScrollButton(scroll: scroll, namespace: inputNS)
                    .offset(y: -(Self.controlSize + Theme.spacing.md))
            }
            .frame(maxWidth: .infinity)
        }
        .animation(replyPreviewAnimation, value: store.replyTarget?.id)
        .animation(replyPreviewAnimation, value: previews.hasSeparate)
        .animation(previewAnimation, value: previews.hasLink)
        // The container owns the animation: the glass morph is driven by it, not by the button.
        .animation(reduceMotion ? nil : ChatScrollButton.morph, value: scroll.isScrolledUp)
        .onChange(of: keyboard.focusResets) { focused = false }
        .onChange(of: keyboard.focusRestores) { focused = true }
        .onChange(of: text) {
            updateTyping()
            draftSaver?.contentChanged(text)
            store.updateLinkPreview(text)
        }
        .onChange(of: focused) { updateTyping() }
        .onChange(of: recorder.isRecording) { _, recording in
            updateRecordingStatus(recording)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                draftSaver?.flush(text)
            }
        }
        .task(id: store.chatID) {
            draftSaver?.flush(text)
            let saver = DraftAutosaver(store: store)
            draftSaver = saver
            let draft = await saver.load()
            guard !Task.isCancelled, text.isEmpty else { return }
            text = draft
        }
        .onDisappear {
            focused = false
            stopTyping()
            if recorder.isRecording {
                updateRecordingStatus(false)
            }
            recorder.stopPlayback()
            draftSaver?.flush(text)
        }
    }

    private var input: some View {
        VStack(alignment: .leading, spacing: 0) {
            if previews.hasInline {
                ChatComposerPreviews(
                    state: previews,
                    namespace: inputNS,
                    isInline: true,
                    onCancelReply: { store.cancelReply() }
                )
                .padding(.top, Theme.spacing.xs)
                .padding(.horizontal, Theme.spacing.xs)
            }
            inputBlock
        }
        .frame(
            maxWidth: .infinity,
            minHeight: Self.controlSize,
            maxHeight: isExpanded ? inputBarHeight : nil,
            alignment: .leading
        )
        .clipShape(inputShape)
        .glassEffect(
            (clearGlass ? Glass.clear : Glass.regular).interactive(),
            in: inputShape
        )
        .glassEffectID("messageInput", in: inputNS)
        .animation(.smooth(duration: 0.2), value: isExpanded)
        .animation(.smooth(duration: 0.2), value: inputBarHeight)
    }

    private var inputBlock: some View {
        HStack(alignment: .bottom, spacing: 0) {
            field
            if !isExpanded {
                ChatFooterSendView(
                    text: $text,
                    barHeight: $inputBarHeight,
                    isRecordingLocked: $isRecordingLocked,
                    hasPendingRecording: hasPendingRecording,
                    isSending: isSendingRecording || recorder.isEncoding,
                    onSendRecording: sendRecording
                )
            }
        }
        .padding(.leading, hasPendingRecording ? Theme.spacing.xs : Theme.spacing.lg)
        .padding(.trailing, Theme.spacing.xs)
    }

    private var field: some View {
        ZStack(alignment: .leading) {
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
            } else {
                ChatFooterTextView(focused: $focused, text: animatedText)
                    .onTapGesture {
                        focused = true
                    }
            }
        }
        .frame(maxWidth: .infinity, minHeight: Self.controlSize, alignment: .leading)
    }

    /// The field grows by a line at a time; animate the composer's height with it.
    private var animatedText: Binding<String> {
        Binding(
            get: { text },
            set: { value in
                withAnimation(.smooth(duration: 0.2)) {
                    text = value
                }
            }
        )
    }
}

#if DEBUG
    #Preview {
        ChatFooterView(scroll: ChatScrollModel())
            .environment(MessagesStore())
            .environment(KeyboardTracker())
            .environment(BloomManager(backend: MockAPI()))
            .padding(.vertical, KeyboardTracker.hiddenPadding)
    }
#endif
