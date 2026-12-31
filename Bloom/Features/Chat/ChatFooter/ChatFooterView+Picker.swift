//
//  ChatFooterView+Picker.swift
//  Bloom
//

import BloomCore
import SwiftUI

extension ChatFooterView {
    func openPicker() {
        let keyboardHeight = keyboard.keyboardVisibleHeight
        let height = keyboardHeight ?? KeyboardHeightStore.shared.preferredHeight
        picker.restoresKeyboard = keyboardHeight != nil
        focused = false
        keyboard.dismiss()
        keyboard.holdForAttachmentPicker(
            height: height,
            usingKeyboardAnimation: keyboardHeight != nil
        )
        picker.hasOpened = true
        picker.isPresented = true
    }

    func closePicker() {
        let restoresKeyboard = picker.restoresKeyboard
        picker.restoresKeyboard = false
        if restoresKeyboard {
            keyboard.handOffAttachmentPickerToKeyboard()
            keyboard.focusComposer()
        } else {
            keyboard.releaseAttachmentPicker()
        }
        picker.isPresented = false
    }

    func sendSelectedMedia() {
        let assets = picker.selectedAssets
        guard !assets.isEmpty else { return }
        picker.selectedAssets = []
        closePicker()
        ChatAttachmentSender.send(assets: assets, store: store, manager: bloomManager)
    }
}
