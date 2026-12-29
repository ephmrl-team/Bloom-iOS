//
//  ChatFooterRecordingView.swift
//  Bloom
//

import SwiftUI

/// The finished voice recording waiting to be sent: play button, waveform and trim handles.
struct ChatFooterRecordingView: View {
    private enum TrimHandle {
        case start
        case end
    }

    let recorder: AudioRecorderManager
    let isSending: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: Theme.composer.recordingGap) {
            playButton
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    ChatFooterWaveformView(
                        samples: recorder.recordedSamples,
                        waveColor: Theme.colors.secondaryText,
                        playedColor: Theme.colors.text,
                        playbackProgress: recorder.playbackProgress,
                        trimStart: recorder.trimStart,
                        trimEnd: recorder.trimEnd,
                        showsTrimHandles: true,
                        showsGlow: false,
                        barWidth: 2,
                        barSpacing: 2,
                        minBarHeight: 4,
                        maxBarHeight: 28,
                        fitsAll: true,
                        fadesLeadingEdge: false
                    )
                    .animation(reduceMotion ? nil : .smooth(duration: 0.12), value: recorder.playbackProgress)
                    trimHandle(.start, width: geometry.size.width)
                    trimHandle(.end, width: geometry.size.width)
                }
                .coordinateSpace(name: "voiceWaveform")
            }
            .frame(maxWidth: .infinity)
            .frame(height: Theme.composer.controlSize)
        }
        .padding(.trailing, Theme.composer.recordingGap)
        .frame(height: Theme.composer.controlSize)
    }

    private var playButton: some View {
        Button {
            recorder.togglePlayback()
        } label: {
            ZStack {
                if recorder.isPlaying {
                    playIcon("pause")
                        .transition(.blurReplace)
                } else {
                    playIcon("play")
                        .transition(.blurReplace)
                }
            }
            .animation(.smooth(duration: 0.18), value: recorder.isPlaying)
            .frame(width: Theme.composer.actionSize, height: Theme.composer.actionSize)
            .background(
                Theme.colors.foregroundTransparent,
                in: RoundedRectangle(cornerRadius: Theme.radius.composerInner, style: .continuous)
            )
            .frame(width: Theme.composer.actionSize, height: Theme.composer.controlSize)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isSending || recorder.isEncoding)
        .accessibilityLabel(recorder.isPlaying ? "Pause voice message" : "Play voice message")
        .accessibilityIdentifier("chatPlayRecordingButton")
    }

    private func playIcon(_ name: String) -> some View {
        Image(name)
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: 20, height: 20)
            .foregroundStyle(Theme.colors.text)
    }

    private func trimHandle(_ handle: TrimHandle, width: CGFloat) -> some View {
        let fraction = handle == .start ? recorder.trimStart : recorder.trimEnd
        let usable = max(width - 12, 1)
        let handleX = 6 + CGFloat(fraction) * usable
        return Capsule()
            .fill(Theme.colors.text)
            .frame(width: 3, height: 28)
            .frame(width: 24, height: Theme.composer.controlSize)
            .contentShape(Rectangle())
            .position(x: handleX, y: Theme.composer.controlSize / 2)
            .gesture(trimGesture(handle, usable: usable))
            .allowsHitTesting(!isSending)
            .accessibilityLabel(handle == .start ? "Trim start" : "Trim end")
            .accessibilityIdentifier(handle == .start ? "chatTrimStartHandle" : "chatTrimEndHandle")
    }

    private func trimGesture(_ handle: TrimHandle, usable: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named("voiceWaveform"))
            .onChanged { value in
                let newFraction = Double((value.location.x - 6) / usable)
                if handle == .start {
                    recorder.setTrimStart(newFraction)
                } else {
                    recorder.setTrimEnd(newFraction)
                }
            }
            .onEnded { _ in
                recorder.commitTrim()
            }
    }
}
