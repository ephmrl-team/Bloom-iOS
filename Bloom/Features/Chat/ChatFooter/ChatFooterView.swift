//
//  ChatFooterView.swift
//  Bloom
//
//  Created by Аскольд on 12.08.2026.
//

import BloomCore
import SwiftUI

struct ChatFooterView: View {
    /// One height for the bar and the send circle: the glass morph needs both to line up.
    private static let controlSize = ChatFooterSendView.size

    let scroll: ChatScrollModel

    @State private var text: String = ""
    @State private var inputBarHeight: CGFloat = Self.controlSize
    @State private var isRecordingLocked: Bool = false
    @State private var typingTask: Task<Void, Never>?
    @State private var draftTask: Task<Void, Never>?
    @State private var hasDraft = false

    @FocusState private var focused: Bool
    @Namespace private var inputNS
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(KeyboardTracker.self) private var keyboard
    @Environment(MessagesStore.self) private var store
    @AppStorage(ClearGlassSetting.storageKey) private var clearGlass = false

    private var isExpanded: Bool {
        inputBarHeight > Self.controlSize
    }

    private var hasText: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        GlassEffectContainer(spacing: Theme.spacing.lg) {
            HStack(alignment: .bottom, spacing: Theme.spacing.md) {
                input
                if hasText {
                    ChatFooterSendView(
                        text: $text,
                        barHeight: $inputBarHeight,
                        isRecordingLocked: $isRecordingLocked,
                        namespace: inputNS
                    )
                    // The transition belongs to the view that is inserted, and the
                    // container spacing (16) is wider than the 12 pt gap so the glass
                    // grows out of the input instead of popping in.
                    .glassEffectTransition(reduceMotion ? .identity : .matchedGeometry)
                }
            }
            .overlay(alignment: .topTrailing) {
                ChatScrollButton(scroll: scroll, namespace: inputNS)
                    .offset(y: -(Self.controlSize + Theme.spacing.md))
            }
            .frame(maxWidth: .infinity)
        }
        .animation(.smooth(duration: 0.235), value: hasText)
        // The container owns the animation: the glass morph is driven by it, not by the button.
        .animation(reduceMotion ? nil : ChatScrollButton.morph, value: scroll.isScrolledUp)
        .onChange(of: keyboard.focusResets) { focused = false }
        .onChange(of: keyboard.focusRestores) { focused = true }
        .onChange(of: text) {
            updateTyping()
            scheduleDraftSave()
        }
        .onChange(of: focused) { updateTyping() }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                flushDraft()
            }
        }
        .task(id: store.chatID) {
            await loadDraft()
        }
        .onDisappear {
            focused = false
            stopTyping()
            flushDraft()
        }
    }

    private func loadDraft() async {
        let draft = await store.loadDraft()
        guard !Task.isCancelled, text.isEmpty else { return }
        text = draft
        hasDraft = !draft.isEmpty
    }

    private func scheduleDraftSave() {
        draftTask?.cancel()
        let content = text
        let shouldDelete = content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        guard !shouldDelete || hasDraft else { return }
        let store = store
        draftTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            if shouldDelete {
                await store.deleteDraft()
                hasDraft = false
            } else {
                await store.saveDraft(content)
                hasDraft = true
            }
        }
    }

    private func flushDraft() {
        draftTask?.cancel()
        draftTask = nil
        let content = text
        let shouldDelete = content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        guard !shouldDelete || hasDraft else { return }
        let store = store
        Task { @MainActor in
            if shouldDelete {
                await store.deleteDraft()
                hasDraft = false
            } else {
                await store.saveDraft(content)
                hasDraft = true
            }
        }
    }

    private func updateTyping() {
        guard focused, hasText else {
            stopTyping()
            return
        }

        startTyping()
    }

    private func startTyping() {
        guard typingTask == nil else { return }

        store.startTyping()
        typingTask = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(3))
                guard !Task.isCancelled else { return }
                store.startTyping()
            }
        }
    }

    private func stopTyping() {
        guard typingTask != nil else { return }

        typingTask?.cancel()
        typingTask = nil
        store.stopTyping()
    }

    private var input: some View {
        ZStack(alignment: .leading) {
            if isExpanded {
                HStack(spacing: Theme.spacing.xs) {
                    ChatFooterVoiceView(isRecordingLocked: isRecordingLocked)
                }
            } else {
                ChatFooterTextView(focused: $focused, text: animatedText)
            }
        }
        .frame(
            maxWidth: .infinity,
            minHeight: Self.controlSize,
            maxHeight: isExpanded ? inputBarHeight : nil,
            alignment: .leading
        )
        .clipShape(RoundedRectangle(cornerRadius: Theme.radius.composer))
        .glassEffect(
            (clearGlass ? Glass.clear : Glass.regular).interactive(),
            in: RoundedRectangle(cornerRadius: Theme.radius.composer)
        )
        .glassEffectID("messageInput", in: inputNS)
        .onTapGesture {
            focused = true
        }
        .animation(.smooth(duration: 0.2), value: isExpanded)
        .animation(.smooth(duration: 0.2), value: inputBarHeight)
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

#Preview {
    ChatFooterView(scroll: ChatScrollModel())
        .environment(MessagesStore())
        .environment(KeyboardTracker())
        .padding(.vertical, KeyboardTracker.hiddenPadding)
}
