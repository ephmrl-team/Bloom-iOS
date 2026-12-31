//
//  ChatAttachmentPickerOverlay.swift
//  Bloom
//

import SwiftUI
import UIKit

/// Custom edge-to-edge bottom sheet for the chat picker: starts at keyboard height, can be
/// pulled up to a large detent, and leaves the chat outside tappable while only partially open.
struct ChatAttachmentPickerOverlay: View {
    private enum Mode {
        case gallery
        case files

        var title: LocalizedStringKey {
            switch self {
            case .gallery:
                return "Gallery"
            case .files:
                return "Files"
            }
        }
    }

    private static let buttonSize: CGFloat = 48

    let picker: ChatPickerModel
    let topInset: CGFloat
    let bottomInset: CGFloat
    let onCameraImage: (UIImage) -> Void

    @Environment(KeyboardTracker.self) private var keyboard
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var bottomNS
    @State private var mode: Mode = .gallery

    var body: some View {
        GeometryReader { proxy in
            let metrics = SheetMetrics(
                size: proxy.size,
                topInset: topInset,
                bottomInset: bottomInset,
                initialHeight: keyboard.visibleHeight ?? KeyboardHeightStore.shared.preferredHeight
            )
            ZStack(alignment: .bottom) {
                ChatPickerScrim(picker: picker, metrics: metrics)
                ChatPickerSheetContent(
                    picker: picker,
                    metrics: metrics,
                    callbacks: callbacks
                )
                .frame(height: metrics.maxHeight)
                bottomBar
                    .frame(maxWidth: .infinity)
                    .offset(y: picker.isPresented ? 0 : bottomBarHideOffset)
                    .simultaneousGesture(dragGesture(metrics: metrics))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .animation(reduceMotion ? nil : keyboard.animation, value: picker.isPresented)
        }
        .ignoresSafeArea()
        .allowsHitTesting(picker.isPresented)
        .accessibilityHidden(!picker.isPresented)
        .onChange(of: picker.isPresented) { _, presented in
            if presented {
                picker.sheetOffset = nil
            }
        }
    }

    private var callbacks: AttachmentPickerCallbacks {
        AttachmentPickerCallbacks(
            onCameraImage: { image in
                close()
                onCameraImage(image)
            },
            onPhotoData: { _ in },
            onAction: { _ in },
            onSelectionChanged: { assets in
                picker.selectedAssets = assets
            }
        )
    }

    private func dragGesture(metrics: SheetMetrics) -> some Gesture {
        DragGesture(minimumDistance: 4, coordinateSpace: .global)
            .onChanged { value in
                let start = picker.dragStartOffset
                    ?? picker.beginDrag(collapsedOffset: metrics.collapsedOffset)
                picker.updateDrag(
                    start: start,
                    translation: value.translation.height,
                    collapsedOffset: metrics.collapsedOffset
                )
            }
            .onEnded { value in
                let start = picker.dragStartOffset ?? metrics.collapsedOffset
                let velocity = (value.predictedEndTranslation.height - value.translation.height) / 0.3
                let target = picker.endDrag(
                    start: start,
                    translation: value.translation.height,
                    velocity: velocity,
                    collapsedOffset: metrics.collapsedOffset
                )
                withAnimation(reduceMotion ? nil : keyboard.animation) {
                    picker.sheetOffset = target
                }
            }
    }

    private var bottomBarHideOffset: CGFloat {
        bottomInset + Theme.spacing.lg + Self.buttonSize + Theme.spacing.sm
    }

    private var bottomBar: some View {
        GlassEffectContainer(spacing: Theme.spacing.md) {
            HStack(spacing: Theme.spacing.md) {
                Spacer(minLength: 0)
                if !picker.selectedAssets.isEmpty {
                    selectedStrip
                }
                formatMenu
            }
        }
        .padding(.horizontal, Theme.spacing.xxxl)
        .padding(.top, Theme.spacing.sm)
        .padding(.bottom, Theme.spacing.xxxl)
        .animation(
            reduceMotion ? nil : ChatScrollButton.morph,
            value: picker.selectedAssets.count
        )
    }

    private var selectedStrip: some View {
        AttachmentSelectedStrip(assets: picker.selectedAssets)
            .glassEffect(.clear.tint(Theme.colors.black.opacity(0.5)), in: Capsule())
            .glassEffectID("selectedMedia", in: bottomNS)
            .glassEffectTransition(reduceMotion ? .identity : .matchedGeometry)
    }

    private var formatMenu: some View {
        Menu {
            Button("Gallery") { mode = .gallery }
            Button("Files") { mode = .files }
        } label: {
            Text(mode.title)
                .font(.system(size: 17, weight: .medium, design: .rounded))
                .foregroundStyle(Theme.colors.white)
                .padding(.horizontal, Theme.spacing.xl)
                .frame(height: Self.buttonSize)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .glassEffect(.clear.tint(Theme.colors.black.opacity(0.5)).interactive(), in: Capsule())
        .glassEffectID("formatMenu", in: bottomNS)
    }

    private func close() {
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
}

private struct ChatPickerSheetContent: View {
    let picker: ChatPickerModel
    let metrics: SheetMetrics
    let callbacks: AttachmentPickerCallbacks

    var body: some View {
        ZStack {
            if picker.hasOpened {
                ChatAttachmentPickerControllerView(
                    callbacks: callbacks,
                    picker: picker,
                    collapsedOffset: metrics.collapsedOffset
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.colors.secondaryBackground)
        .clipShape(UnevenRoundedRectangle(
            topLeadingRadius: Theme.radius.xxxl,
            bottomLeadingRadius: 0,
            bottomTrailingRadius: 0,
            topTrailingRadius: Theme.radius.xxxl,
            style: .continuous
        ))
        .offset(y: picker.isPresented ? currentOffset : metrics.maxHeight)
    }

    private var currentOffset: CGFloat {
        let offset = picker.sheetOffset ?? metrics.collapsedOffset
        return min(metrics.collapsedOffset, max(0, offset))
    }
}

private struct ChatPickerScrim: View {
    let picker: ChatPickerModel
    let metrics: SheetMetrics

    var body: some View {
        let offset = picker.isPresented ? currentOffset : metrics.maxHeight
        let expansion = picker.isPresented ? metrics.expansion(forOffset: offset) : 0
        Theme.colors.black
            .opacity(0.4 * expansion)
            .ignoresSafeArea()
            .allowsHitTesting(false)
    }

    private var currentOffset: CGFloat {
        let offset = picker.sheetOffset ?? metrics.collapsedOffset
        return min(metrics.collapsedOffset, max(0, offset))
    }
}

private struct SheetMetrics {
    let maxHeight: CGFloat
    let collapsedOffset: CGFloat
    let bottomInset: CGFloat

    init(size: CGSize, topInset: CGFloat, bottomInset: CGFloat, initialHeight: CGFloat) {
        let maxHeight = max(1, size.height - topInset - Theme.spacing.sm)
        self.maxHeight = maxHeight
        collapsedOffset = maxHeight - min(initialHeight, maxHeight)
        self.bottomInset = bottomInset
    }

    func expansion(forOffset offset: CGFloat) -> CGFloat {
        guard collapsedOffset > 0 else { return 0 }
        return min(1, max(0, 1 - offset / collapsedOffset))
    }
}
