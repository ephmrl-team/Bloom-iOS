//
//  QRCodeScreenLayer.swift
//  Bloom
//

import BlurSwiftUI
import BlurUIKit
import SwiftUI

enum QRCodeMode {
    case myCode
    case scan
}

/// The QR page content: live camera, blur overlay, the user's card or scanner, and the mode picker.
struct QRCodeScreenLayer: View {
    @Binding var mode: QRCodeMode
    let username: String
    let isActive: Bool
    let onScan: (String) async -> Bool

    @State private var artwork: QRCodeArtwork?
    @State private var scanState = QRCodeScanState.idle
    @State private var trackingRect: CGRect?
    @State private var scanTask: Task<Void, Never>?
    @State private var cooldownValue: String?
    @State private var cooldownUntil: Date?

    private var payload: String {
        QRCodePayload.make(for: username)
    }

    var body: some View {
        ZStack {
            QRCodeCameraPreview(isActive: isActive, onCode: handleCode)
                .ignoresSafeArea()

            QRCodeBlurOverlay()
                .opacity(mode == .myCode ? 1 : 0)
                .animation(.smooth(duration: Theme.qrCode.blurAnimationDuration), value: mode)
                .ignoresSafeArea()
                .allowsHitTesting(false)

            QRCodeScanOverlay(state: scanState, trackingRect: trackingRect)
                .opacity(mode == .scan ? 1 : 0)
                .animation(.smooth(duration: Theme.qrCode.blurAnimationDuration), value: mode)
                .ignoresSafeArea()
                .allowsHitTesting(false)

            VStack(spacing: 0) {
                Spacer(minLength: 0)
                QRCodeMyCodeView(username: username, artwork: artwork)
                    .opacity(mode == .myCode ? 1 : 0)
                    .allowsHitTesting(mode == .myCode)
                Spacer(minLength: 0)
            }
            .ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer(minLength: 0)
                QRCodeModePicker(mode: $mode)
                    .padding(.bottom, Theme.qrCode.pickerBottomPadding)
            }
            .ignoresSafeArea(edges: .bottom)
        }
        .task(id: payload) {
            if let cached = QRCodeImageGenerator.cachedArtwork(for: payload) {
                artwork = cached
            } else {
                artwork = await QRCodeImageGenerator.artwork(for: payload)
            }
        }
        .onChange(of: mode) { _, newMode in
            resetScan()
            if newMode == .scan {
                scanState = .idle
            }
        }
        .onDisappear {
            scanTask?.cancel()
            scanTask = nil
        }
    }

    private func handleCode(_ value: String, rect: CGRect) {
        guard mode == .scan else { return }
        let valid = rect.width > 8 && rect.height > 8 && rect.midX.isFinite && rect.midY.isFinite
        if scanState == .tracking {
            if valid {
                trackingRect = smoothed(rect)
            }
            return
        }
        guard scanState == .idle else { return }
        if cooldownValue == value, let cooldownUntil, Date() < cooldownUntil {
            return
        }
        startTracking(value: value, rect: valid ? rect : nil)
    }

    private func startTracking(value: String, rect: CGRect?) {
        scanState = .tracking
        trackingRect = rect
        scanTask?.cancel()
        scanTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(Theme.qrCode.scanTrackMilliseconds))
            guard !Task.isCancelled else { return }
            let handled = await onScan(value)
            guard !Task.isCancelled else { return }
            if handled {
                scanState = .idle
                trackingRect = nil
            } else {
                failScan(value: value)
            }
        }
    }

    private func failScan(value: String) {
        scanState = .failure
        cooldownValue = value
        cooldownUntil = Date().addingTimeInterval(3)
        ChatMentionFeedback.playHaptic()
        scanTask?.cancel()
        scanTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(Theme.qrCode.scanFailureMilliseconds))
            guard !Task.isCancelled else { return }
            scanState = .idle
            trackingRect = nil
        }
    }

    private func resetScan() {
        scanTask?.cancel()
        scanTask = nil
        scanState = .idle
        trackingRect = nil
    }

    private func smoothed(_ rect: CGRect) -> CGRect {
        guard let current = trackingRect else { return rect }
        let factor: CGFloat = 0.35
        return CGRect(
            x: current.origin.x + (rect.origin.x - current.origin.x) * factor,
            y: current.origin.y + (rect.origin.y - current.origin.y) * factor,
            width: current.width + (rect.width - current.width) * factor,
            height: current.height + (rect.height - current.height) * factor
        )
    }
}

private struct QRCodeBlurOverlay: View {
    var body: some View {
        VariableBlur(direction: .down)
            .minimumBlurRadius(Theme.qrCode.blurRadius)
            .maximumBlurRadius(Theme.qrCode.blurRadius)
            .dimmingTintColor(Theme.colors.black)
            .dimmingAlpha(.constant(alpha: Theme.qrCode.blurTintOpacity))
            .dimmingFullColorInset(.relative(fraction: 1))
            .dimmingClearExtension(nil)
            .passesTouchesThrough(true)
    }
}
