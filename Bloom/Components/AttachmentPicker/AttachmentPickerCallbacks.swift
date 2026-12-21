//
//  AttachmentPickerCallbacks.swift
//  Bloom
//

import UIKit

/// Callbacks from the UIKit picker back to its SwiftUI presenter.
struct AttachmentPickerCallbacks {
    let onCameraImage: (UIImage) -> Void
    let onPhotoData: (Data) -> Void
    let onAction: (AttachmentPickerAction) -> Void
}
