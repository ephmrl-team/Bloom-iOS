//
//  AttachmentPickerSheet.swift
//  Bloom
//

import SwiftUI
import UIKit

/// Native bottom sheet hosting the pure UIKit photo picker for avatar selection.
struct AttachmentPickerSheet: View {
    private static let buttonSize: CGFloat = 48

    let extraActions: [AttachmentPickerAction]
    let onCameraImage: (UIImage) -> Void
    let onPhotoData: (Data) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        AttachmentPickerControllerView(
            extraActions: extraActions,
            allowsMultipleSelection: false,
            callbacks: AttachmentPickerCallbacks(
                onCameraImage: { image in
                    dismiss()
                    onCameraImage(image)
                },
                onPhotoData: { data in
                    dismiss()
                    onPhotoData(data)
                },
                onAction: { action in
                    dismiss()
                    action.action()
                },
                onSelectionChanged: nil
            )
        )
        .overlay(alignment: .bottom) { bottomBar }
        .ignoresSafeArea(.container, edges: .bottom)
        .presentationDetents([.fraction(0.6), .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(Theme.radius.xxxl)
    }

    private var bottomBar: some View {
        HStack(spacing: Theme.spacing.md) {
            Button {
                dismiss()
            } label: {
                Image("chevron.left")
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 30, height: 30)
                    .foregroundStyle(Theme.colors.white)
                    .frame(width: Self.buttonSize, height: Self.buttonSize)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .glassEffect(.clear.tint(Theme.colors.black.opacity(0.5)).interactive(), in: .circle)
            .accessibilityLabel("Close")
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Theme.spacing.xxxl)
        .padding(.top, Theme.spacing.sm)
        .padding(.bottom, Theme.spacing.xxxl)
    }
}

struct AttachmentPickerControllerView: UIViewControllerRepresentable {
    let extraActions: [AttachmentPickerAction]
    let allowsMultipleSelection: Bool
    let callbacks: AttachmentPickerCallbacks

    func makeUIViewController(context: Context) -> AttachmentPickerViewController {
        AttachmentPickerViewController(
            extraActions: extraActions,
            allowsMultipleSelection: allowsMultipleSelection,
            callbacks: callbacks
        )
    }

    func updateUIViewController(_ uiViewController: AttachmentPickerViewController, context: Context) {}
}
