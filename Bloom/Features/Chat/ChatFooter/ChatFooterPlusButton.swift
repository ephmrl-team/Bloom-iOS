//
//  ChatFooterPlusButton.swift
//  Bloom
//
//  Created by Аскольд on 28.12.2026.
//

import SwiftUI

struct ChatFooterPlusButton: View {
    let namespace: Namespace.ID
    var isDelete: Bool = false
    var isPickerOpen: Bool = false
    var action: () -> Void = {}

    @AppStorage(ClearGlassSetting.storageKey) private var clearGlass = false

    var body: some View {
        Button(action: action) {
            ZStack {
                if isDelete {
                    icon("trash")
                        .transition(.blurReplace)
                } else {
                    icon("plus")
                        .rotationEffect(.degrees(isPickerOpen ? 45 : 0))
                        .animation(.smooth(duration: 0.235), value: isPickerOpen)
                        .transition(.blurReplace)
                }
            }
            .animation(.smooth(duration: 0.18), value: isDelete)
            .frame(width: Theme.composer.controlSize, height: Theme.composer.controlSize)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .glassEffect(
            (clearGlass ? Glass.clear : Glass.regular).interactive(),
            in: .circle
        )
        .glassEffectID("plusButton", in: namespace)
        .accessibilityLabel(isDelete ? "Delete voice recording" : "Add attachment")
        .accessibilityIdentifier(isDelete ? "chatDeleteRecordingButton" : "chatPlusButton")
    }

    private func icon(_ name: String) -> some View {
        Image(name)
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: Theme.composer.plusIconSize, height: Theme.composer.plusIconSize)
            .foregroundStyle(Theme.colors.text)
    }
}
