//
//  AttachmentPickerSheet.swift
//  Bloom
//

import SwiftUI
import UIKit

/// Native bottom sheet hosting a pure UIKit photo picker: camera first, optional actions next,
/// then an edge-to-edge photo grid. The sheet presentation stays native so it stays detached from
/// the screen edges on modern iOS.
struct AttachmentPickerSheet: View {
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

    let extraActions: [AttachmentPickerAction]
    let onCameraImage: (UIImage) -> Void
    let onPhotoData: (Data) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var mode: Mode = .gallery

    var body: some View {
        AttachmentPickerControllerView(
            extraActions: extraActions,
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
                }
            )
        )
        .overlay(alignment: .bottom) {
            bottomBar
        }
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
        }
        .padding(.horizontal, Theme.spacing.xxxl)
        .padding(.top, Theme.spacing.sm)
        .padding(.bottom, Theme.spacing.xxxl)
    }
}

private struct AttachmentPickerControllerView: UIViewControllerRepresentable {
    let extraActions: [AttachmentPickerAction]
    let callbacks: AttachmentPickerCallbacks

    func makeUIViewController(context: Context) -> AttachmentPickerViewController {
        AttachmentPickerViewController(extraActions: extraActions, callbacks: callbacks)
    }

    func updateUIViewController(_ uiViewController: AttachmentPickerViewController, context: Context) {}
}
