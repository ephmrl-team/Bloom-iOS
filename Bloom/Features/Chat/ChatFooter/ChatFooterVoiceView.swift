//
//  ChatFooterVoiceView.swift
//  Bloom
//
//  Created by Аскольд on 16.08.2026.
//

import SwiftUI

struct ChatFooterVoiceView: View {
    let recorder: AudioRecorderManager
    let isRecordingLocked: Bool
    let onStop: (TimeInterval) -> Void

    var body: some View {
        HStack(spacing: Theme.spacing.sm) {
            ChatFooterWaveformView(samples: recorder.samples)
                .frame(maxWidth: .infinity)
                .frame(height: Theme.composer.controlSize)

            elapsedTimeView
                .frame(minWidth: 40, alignment: .trailing)

            stopButton
        }
        .padding(.trailing, Theme.spacing.micro)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 64)
        .onChange(of: isRecordingLocked) { _, locked in
            guard locked else { return }
            Task {
                let started = await recorder.startRecording()
                if !started {
                    onStop(0)
                }
            }
        }
    }

    private var stopButton: some View {
        Button {
            Task {
                let duration = await recorder.stopRecording()
                onStop(duration)
            }
        } label: {
            Image("square")
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: 20, height: 20)
                .foregroundStyle(Theme.colors.red)
                .frame(width: 36, height: 36)
                .background(Theme.colors.red.opacity(0.35), in: Circle())
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Stop recording")
        .accessibilityIdentifier("stopRecordingButton")
    }

    @ViewBuilder
    private var elapsedTimeView: some View {
        if let startDate = recorder.recordingStartDate {
            TimelineView(.periodic(from: startDate, by: 1)) { context in
                let elapsed = max(0, Int(context.date.timeIntervalSince(startDate)))
                timeText(elapsed)
            }
        } else {
            timeText(Int(recorder.lastRecordedDuration))
        }
    }

    private func timeText(_ elapsedSeconds: Int) -> some View {
        Text(formattedTime(elapsedSeconds))
            .font(.system(.subheadline, design: .rounded, weight: .medium))
            .monospacedDigit()
            .contentTransition(.numericText(value: Double(elapsedSeconds)))
            .animation(.smooth(duration: 0.235), value: elapsedSeconds)
    }

    private func formattedTime(_ elapsedSeconds: Int) -> String {
        String(format: "%02d:%02d", elapsedSeconds / 60, elapsedSeconds % 60)
    }
}
