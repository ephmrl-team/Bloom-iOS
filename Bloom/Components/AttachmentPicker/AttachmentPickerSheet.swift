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
    let extraActions: [AttachmentPickerAction]
    let onCameraImage: (UIImage) -> Void
    let onPhotoData: (Data) -> Void

    @Environment(\.dismiss) private var dismiss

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
        .ignoresSafeArea(.container, edges: .bottom)
        .presentationDetents([.fraction(0.72), .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(Theme.radius.xxxl)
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
