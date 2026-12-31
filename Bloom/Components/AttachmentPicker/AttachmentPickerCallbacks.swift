//
//  AttachmentPickerCallbacks.swift
//  Bloom
//

import Photos
import UIKit

/// Callbacks from the UIKit picker back to its SwiftUI presenter.
struct AttachmentPickerCallbacks {
    let onCameraImage: (UIImage) -> Void
    let onPhotoData: (Data) -> Void
    let onAction: (AttachmentPickerAction) -> Void
    let onSelectionChanged: (([PHAsset]) -> Void)?
}
