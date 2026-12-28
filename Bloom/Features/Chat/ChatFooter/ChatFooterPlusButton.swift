//
//  ChatFooterPlusButton.swift
//  Bloom
//
//  Created by Аскольд on 28.12.2026.
//

import SwiftUI

struct ChatFooterPlusButton: View {
    let namespace: Namespace.ID

    @AppStorage(ClearGlassSetting.storageKey) private var clearGlass = false

    var body: some View {
        Button {
            // shortcut: attachments are not wired into chat yet, hook the picker here.
        } label: {
            Image("plus")
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: Theme.composer.plusIconSize, height: Theme.composer.plusIconSize)
                .foregroundStyle(Theme.colors.text)
                .frame(width: Theme.composer.controlSize, height: Theme.composer.controlSize)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .glassEffect(
            (clearGlass ? Glass.clear : Glass.regular).interactive(),
            in: .circle
        )
        .glassEffectID("plusButton", in: namespace)
        .accessibilityLabel("Add attachment")
        .accessibilityIdentifier("chatPlusButton")
    }
}
