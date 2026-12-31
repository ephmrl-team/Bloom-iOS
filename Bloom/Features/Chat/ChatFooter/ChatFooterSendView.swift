//
//  ChatFooterSendView.swift
//  Bloom
//
//  Created by Аскольд on 13.08.2026.
//

import BloomCore
import SwiftUI

struct ChatFooterSendView: View {
    @Binding var text: String
    @Binding var barHeight: CGFloat
    @Binding var isRecordingLocked: Bool
    @Binding var isHolding: Bool
    let hasPendingRecording: Bool
    let isSending: Bool
    let onSendRecording: () -> Void
    let onSendMedia: () -> Void

    @Environment(MessagesStore.self) private var store
    @Environment(ChatPickerModel.self) private var picker
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(AppAccent.storageKey) private var accentRaw = AppAccent.blue.rawValue

    @State private var holdTask: Task<Void, Never>?

    private var accent: AppAccent {
        AppAccent(rawValue: accentRaw) ?? .blue
    }

    private var hasText: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var hasSelectedMedia: Bool {
        !picker.selectedAssets.isEmpty
    }

    private var showsSend: Bool {
        hasText || hasPendingRecording || hasSelectedMedia
    }

    private var circleTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .scale(scale: 0.5)
            .combined(with: .opacity)
            .combined(with: .blur(radius: 4))
    }

    private var arrowTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        let insertion = AnyTransition.offset(y: 12)
            .combined(with: .opacity)
            .combined(with: .blur(radius: 3))
        let removal = AnyTransition.offset(y: -12)
            .combined(with: .opacity)
            .combined(with: .blur(radius: 3))
        return .asymmetric(insertion: insertion, removal: removal)
    }

    private var waveformTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .scale(scale: 0.6)
            .combined(with: .opacity)
            .combined(with: .blur(radius: 3))
    }

    var body: some View {
        Button {
            if hasSelectedMedia {
                onSendMedia()
                if hasText {
                    send()
                }
            } else if hasText {
                send()
            } else if hasPendingRecording {
                onSendRecording()
            }
        } label: {
            ZStack {
                if showsSend {
                    Circle()
                        .fill(accent.color)
                        .transition(circleTransition)
                    Image("arrow.up")
                        .renderingMode(.template)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 22, height: 22)
                        .foregroundStyle(accent.contentColor)
                        .transition(arrowTransition)
                } else {
                    Image("waveform")
                        .renderingMode(.template)
                        .resizable()
                        .scaledToFit()
                        .frame(
                            width: Theme.composer.waveformIconSize,
                            height: Theme.composer.waveformIconSize
                        )
                        .foregroundStyle(Theme.colors.secondaryText)
                        .transition(waveformTransition)
                }
            }
            .frame(width: Theme.composer.actionSize, height: Theme.composer.actionSize)
            .frame(width: Theme.composer.actionSize, height: Theme.composer.controlSize)
            .contentShape(Rectangle())
        }
        .buttonStyle(InstantPressButtonStyle { pressing in
            handlePress(pressing)
        })
        .disabled(isSending)
        .animation(.smooth(duration: 0.3), value: showsSend)
        .accessibilityLabel(showsSend ? "Send message" : "Record voice message")
        .accessibilityIdentifier("chatSendButton")
    }

    private func handlePress(_ pressing: Bool) {
        guard !showsSend else { return }
        isHolding = pressing
        if pressing {
            startHoldSequence()
        } else {
            cancelHoldSequence()
        }
    }

    private func startHoldSequence() {
        holdTask?.cancel()

        holdTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.15))
            guard !Task.isCancelled else { return }

            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            withAnimation(.smooth(duration: 0.35)) {
                barHeight = 52
            }

            try? await Task.sleep(for: .seconds(0.75))
            guard !Task.isCancelled else { return }

            UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
            withAnimation(.smooth(duration: 0.35)) {
                barHeight = 64
                isRecordingLocked = true
            }
        }
    }

    private func cancelHoldSequence() {
        holdTask?.cancel()
        holdTask = nil

        if !isRecordingLocked {
            withAnimation(.smooth(duration: 0.235)) {
                barHeight = Theme.composer.controlSize
            }
        }
    }

    private func send() {
        store.send(text)
        text = ""
        Task { await store.deleteDraft() }
    }
}

struct InstantPressButtonStyle: ButtonStyle {
    var onPressingChanged: (Bool) -> Void

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .onChange(of: configuration.isPressed) { _, isPressed in
                onPressingChanged(isPressed)
            }
    }
}
