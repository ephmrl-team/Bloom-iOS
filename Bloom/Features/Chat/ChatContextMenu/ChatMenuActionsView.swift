//
//  ChatMenuActionsView.swift
//  Bloom
//

import SwiftUI

/// Copy / Reply / Forward (and Delete for own messages) under the lifted bubble.
struct ChatMenuActionsView: View {
    let actions: ChatMenuActions
    let page: ChatContextMenuModel.MenuPage
    let shown: Bool
    let blur: CGFloat
    let configuration: ChatMenuConfiguration
    let onSelect: (ChatMenuAction) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// One finger, one highlight: it slides to the row under the finger and runs it on release.
    @State private var hovered: ChatMenuAction?
    /// Kept while the highlight fades, so it never slides back to the first row.
    @State private var hoveredIndex = 0

    private var rows: [ChatMenuAction] {
        page == .main ? actions.rows : actions.deleteRows
    }

    var body: some View {
        ZStack(alignment: .top) {
            highlight
            content
        }
        .contentShape(.rect)
        .gesture(drag)
        .padding(.vertical, configuration.menuEdgePadding)
        .blur(radius: blur)
        .opacity(shown ? 1 : 0)
        .animation(configuration.controlAnimation, value: shown)
        .onChange(of: page) { _, _ in
            hovered = nil
            hoveredIndex = 0
        }
    }

    private var content: some View {
        ZStack(alignment: .top) {
            if page == .main {
                list(actions.rows)
                    .transition(swap)
            } else {
                list(actions.deleteRows)
                    .transition(swap)
            }
        }
        .animation(reduceMotion ? configuration.reduceMotionAnimation : configuration.controlAnimation, value: page)
    }

    private func list(_ rows: [ChatMenuAction]) -> some View {
        VStack(spacing: configuration.rowSpacing) {
            ForEach(rows, id: \.self) { action in
                if action == .delete {
                    divider
                }
                row(action)
            }
        }
        .compositingGroup()
    }

    private var swap: AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .asymmetric(
            insertion: .opacity
                .combined(with: .offset(x: 14))
                .combined(with: .blur(radius: 6)),
            removal: .opacity
                .combined(with: .offset(x: -14))
                .combined(with: .blur(radius: 6))
        )
    }

    private var highlight: some View {
        Capsule()
            .fill(Theme.colors.text.opacity(0.1))
            .frame(height: configuration.rowHeight)
            .padding(.horizontal, configuration.rowInset)
            .offset(y: top(of: hoveredIndex))
            .opacity(hovered == nil ? 0 : 1)
            .animation(.easeOut(duration: 0.1), value: hovered)
            .allowsHitTesting(false)
    }

    private func row(_ action: ChatMenuAction) -> some View {
        HStack(spacing: configuration.iconSpacing) {
            if let name = symbol(for: action) {
                Image(name)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: configuration.iconSize, height: configuration.iconSize)
            }
            Text(title(for: action))
                .font(.system(size: configuration.rowFontSize, design: .rounded))
            Spacer(minLength: 0)
        }
        .foregroundStyle(isDestructive(action) ? Theme.colors.red : Theme.colors.text)
        .padding(.horizontal, configuration.rowInset + configuration.rowContentInset)
        .frame(height: configuration.rowHeight)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onSelect(action) }
    }

    private var divider: some View {
        Rectangle()
            .fill(Theme.colors.border)
            .frame(height: configuration.dividerHeight)
            .padding(.horizontal, configuration.rowInset + configuration.rowContentInset)
            .padding(.vertical, configuration.dividerSpacing)
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard let action = action(at: value.location.y), action != hovered else { return }
                let isFirstPress = hovered == nil
                hovered = action
                if isFirstPress {
                    hoveredIndex = rows.firstIndex(of: action) ?? 0
                } else {
                    withAnimation(.smooth(duration: 0.18)) {
                        hoveredIndex = rows.firstIndex(of: action) ?? 0
                    }
                }
                ChatMenuHaptics.select()
            }
            .onEnded { value in
                let action = action(at: value.location.y)
                hovered = nil
                if let action {
                    onSelect(action)
                }
            }
    }

    /// The row under the finger, with the gaps snapping to the nearer one.
    private func action(at locationY: CGFloat) -> ChatMenuAction? {
        let slack = configuration.rowSpacing / 2
        for (index, action) in rows.enumerated() {
            let top = top(of: index)
            if locationY >= top - slack, locationY < top + configuration.rowHeight + slack {
                return action
            }
        }
        return nil
    }

    /// Delete is preceded by the divider, which takes a slot, its own padding and a gap of its own.
    private func top(of index: Int) -> CGFloat {
        let step = configuration.rowHeight + configuration.rowSpacing
        let rule = configuration.dividerHeight + configuration.dividerSpacing * 2
        let dividers = rows.prefix(index + 1).filter { $0 == .delete }.count
        return CGFloat(index) * step + CGFloat(dividers) * (rule + configuration.rowSpacing)
    }

    private func isDestructive(_ action: ChatMenuAction) -> Bool {
        switch action {
        case .delete, .deleteForEveryone, .deleteForMe:
            true
        default:
            false
        }
    }

    private func title(for action: ChatMenuAction) -> LocalizedStringKey {
        switch action {
        case .copy: "Copy"
        case .reply: "Reply"
        case .forward: "Forward"
        case .resend: "Resend"
        case .delete: "Delete"
        case .deleteForEveryone: "Delete for everyone"
        case .deleteForMe: "Delete for me"
        }
    }

    private func symbol(for action: ChatMenuAction) -> String? {
        switch action {
        case .copy: "doc.on.doc"
        case .reply: "arrowshape.turn.left"
        case .forward: "arrowshape.turn.right"
        case .resend: "arrow.clockwise"
        case .delete: "trash"
        case .deleteForEveryone, .deleteForMe: nil
        }
    }
}
