//
//  ChatFooterTextView.swift
//  Bloom
//
//  Created by Аскольд on 16.08.2026.
//

import SwiftUI

struct ChatFooterTextView: View {
    @FocusState.Binding var focused: Bool
    @Binding var text: String
    let isHidden: Bool

    var body: some View {
        TextField(
            "",
            text: $text,
            prompt: Text("Type a message...")
                .font(.system(.headline, design: .rounded, weight: .regular))
                .foregroundStyle(isHidden ? Color.clear : Theme.colors.secondaryText),
            axis: .vertical
        )
        .frame(maxWidth: .infinity, alignment: .leading)
        .lineLimit(1 ... 5)
        .focused($focused)
        .font(.system(.headline, design: .rounded, weight: .regular))
        .padding(.trailing, Theme.spacing.sm)
        .padding(.vertical, 10)
        .foregroundStyle(isHidden ? Color.clear : Theme.colors.text)
        .textFieldStyle(.plain)
        .tint(isHidden ? Color.clear : Theme.colors.primary)
        .accessibilityLabel("Message")
        .accessibilityIdentifier("chatMessageField")
    }
}
