//
//  ProfileAvatarEditBadgeModel.swift
//  Bloom
//

import SwiftUI

/// Drives the profile edit badge with the same appear and hide animations as the chat receipt pill.
@Observable
@MainActor
final class ProfileAvatarEditBadgeModel {
    var flightProgress: CGFloat = 0
    var scaleProgress: CGFloat = 0
    var opacity: Double = 0
    var blur: CGFloat = 0
    var rise: CGFloat = 0
    var iconOpacity: Double = 0
    var isPresented = false

    @ObservationIgnored private var isShown = false
    @ObservationIgnored private var task: Task<Void, Never>?

    func setVisible(_ visible: Bool, reduceMotion: Bool) {
        task?.cancel()
        if visible {
            isShown = true
            isPresented = true
            resetAppearance()
            task = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(16))
                guard let self, !Task.isCancelled, self.isShown else { return }
                self.playAppearance(reduceMotion: reduceMotion)
            }
        } else {
            guard isShown || isPresented else { return }
            isShown = false
            guard !reduceMotion else {
                hideImmediately()
                return
            }
            task = Task { @MainActor [weak self] in
                guard let self else { return }
                await self.playHide()
                guard !Task.isCancelled else { return }
                self.isPresented = false
            }
        }
    }

    private func resetAppearance() {
        flightProgress = 0
        scaleProgress = 0
        opacity = 0
        blur = 0
        rise = 0
        iconOpacity = 0
    }

    private func playAppearance(reduceMotion: Bool) {
        guard !reduceMotion else {
            applyFinalState()
            return
        }
        rise = 24
        blur = 4
        withAnimation(.smooth(duration: 0.375)) {
            flightProgress = 1
        }
        withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
            scaleProgress = 1
            opacity = 1
            blur = 0
            iconOpacity = 1
        }
    }

    private func playHide() async {
        withAnimation(.easeIn(duration: 0.4)) {
            scaleProgress = 0
            opacity = 0
            blur = 4
        }
        try? await Task.sleep(for: .seconds(0.4))
    }

    private func applyFinalState() {
        flightProgress = 1
        scaleProgress = 1
        opacity = 1
        blur = 0
        iconOpacity = 1
    }

    private func hideImmediately() {
        isPresented = false
        resetAppearance()
    }
}
