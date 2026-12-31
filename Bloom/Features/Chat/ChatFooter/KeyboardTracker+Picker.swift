//
//  KeyboardTracker+Picker.swift
//  Bloom
//

import SwiftUI
import UIKit

extension KeyboardTracker {
    /// Manual lift for the composer while the picker holds the keyboard's room. During a swap
    /// with a real keyboard the system safe area moves per frame; subtracting it keeps the
    /// composer's total offset frozen.
    var pickerLift: CGFloat {
        guard let pickerHeight else { return 0 }
        return pickerHeight * (1 - keyboardProgress)
    }

    /// SwiftUI animation matching the keyboard's current duration and curve.
    var animation: Animation {
        switch animationCurve {
        case .easeIn:
            return .easeIn(duration: animationDuration)
        case .easeOut:
            return .easeOut(duration: animationDuration)
        case .easeInOut:
            return .easeInOut(duration: animationDuration)
        case .linear:
            return .linear(duration: animationDuration)
        @unknown default:
            return .smooth(duration: animationDuration)
        }
    }

    /// Lifts the composer and feed as if the keyboard opened, without a real keyboard.
    func holdForAttachmentPicker(height: CGFloat, usingKeyboardAnimation: Bool = false) {
        guard height > 0 else { return }
        if !usingKeyboardAnimation {
            animationDuration = KeyboardHeightStore.shared.preferredDuration
            animationCurve = KeyboardHeightStore.shared.preferredCurve
        }
        pendingPickerRelease = false
        pickerHeight = height
        updateProgress()
        pickerOpenActive = true
        notifyKeyboardObservers()
        pickerOpenActive = false
    }

    /// Drops the picker's hold; the composer and feed return to rest or follow a real keyboard.
    func releaseAttachmentPicker() {
        guard pickerHeight != nil else { return }
        pendingPickerRelease = false
        if keyboardVisibleHeight == nil {
            animationDuration = KeyboardHeightStore.shared.preferredDuration
            animationCurve = KeyboardHeightStore.shared.preferredCurve
        }
        pickerHeight = nil
        updateProgress()
        pickerReleaseActive = true
        notifyKeyboardObservers()
        pickerReleaseActive = false
    }

    /// Hands the picker's lift to an opening keyboard: the picker hold stays as a per-frame
    /// counterweight until the keyboard safe area takes over, then drops silently.
    func handOffAttachmentPickerToKeyboard() {
        guard pickerHeight != nil else { return }
        pendingPickerRelease = true
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(700))
            guard let self, pendingPickerRelease, keyboardVisibleHeight == nil else { return }
            releaseAttachmentPicker()
        }
    }

    func finishPendingPickerReleaseIfNeeded() {
        guard pendingPickerRelease else { return }
        if keyboardVisibleHeight == nil {
            pendingPickerRelease = false
            pickerHeight = nil
            updateProgress()
            notifyKeyboardObservers()
            return
        }
        guard keyboardProgress >= 0.999 else { return }
        pendingPickerRelease = false
        pickerHeight = nil
        updateProgress()
    }
}
