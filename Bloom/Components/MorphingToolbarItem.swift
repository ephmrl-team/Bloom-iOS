//
//  MorphingToolbarItem.swift
//  Bloom
//

import SwiftUI

/// A toolbar item that swaps its content with the system toolbar morph animation when `value` changes.
struct MorphingToolbarItem<Value: Equatable, Content: View>: ToolbarContent {
    let placement: ToolbarItemPlacement
    let value: Value
    private let content: () -> Content

    init(
        placement: ToolbarItemPlacement,
        value: Value,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.placement = placement
        self.value = value
        self.content = content
    }

    var body: some ToolbarContent {
        ToolbarItem(placement: placement) {
            content()
                .animation(.default, value: value)
        }
    }
}
