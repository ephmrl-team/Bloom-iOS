//
//  ChatRowView.swift
//  Bloom
//
// Created by Аскольд on 13.08.2026.
//

import BloomCore
import SwiftUI

/// The chat-list preview bubble. The live feed draws UIKit bubbles instead.
struct ChatRowView: View, Equatable {
    let item: MessageItem
    let isSeen: Bool

    private enum Layout {
        static let sideSpacer: CGFloat = 55
    }

    var body: some View {
        HStack {
            if item.me {
                Spacer(minLength: Layout.sideSpacer)
            }

            VStack(alignment: item.me ? .trailing : .leading, spacing: 0) {
                ChatBubbleContent(item: item)

                if item.me {
                    readReceipt
                }
            }
            .padding(.top, Theme.spacing.lg)

            if !item.me {
                Spacer(minLength: Layout.sideSpacer)
            }
        }
        .contentShape(.rect)
    }

    private var readReceipt: some View {
        Text("Read")
            .font(.system(.subheadline, design: .rounded, weight: .regular))
            .foregroundColor(Theme.colors.secondaryText)
            .padding(.top, isSeen ? Theme.spacing.sm : 0)
            .frame(height: isSeen ? nil : 0, alignment: .top)
            .opacity(isSeen ? 1 : 0)
    }
}
