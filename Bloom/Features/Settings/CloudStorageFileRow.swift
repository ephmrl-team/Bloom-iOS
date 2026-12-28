//
//  CloudStorageFileRow.swift
//  Bloom
//

import BloomCore
import SwiftUI

/// One cloud media file row: thumbhash preview, metadata and an edit-mode checkbox.
struct CloudStorageFileRow: View {
    let file: MediaFile
    let isEditing: Bool
    let isSelected: Bool
    let isPreviewHidden: Bool
    let onSelect: () -> Void
    let onPreview: (CGRect) -> Void

    @State private var thumbnailFrame: CGRect = .zero
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var canPreview: Bool {
        file.attachment?.kind == "image"
    }

    var body: some View {
        Button {
            if isEditing {
                onSelect()
            }
        } label: {
            HStack(spacing: SettingsLayout.rowIconSpacing) {
                if isEditing {
                    SelectionCheckbox(isChecked: isSelected, tint: Theme.colors.blue)
                        .transition(checkboxTransition)
                }
                CloudStorageThumbnailView(attachment: file.attachment)
                    .opacity(isPreviewHidden ? 0 : 1)
                    .onGeometryChange(for: CGRect.self) { proxy in
                        proxy.frame(in: .global)
                    } action: { frame in
                        thumbnailFrame = frame
                    }
                labels
                Spacer(minLength: Theme.spacing.sm)
                size
            }
            .padding(.horizontal, SettingsLayout.rowHorizontalInset)
            .frame(height: SettingsLayout.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.35)
                .onEnded { _ in
                    if !isEditing, canPreview {
                        onPreview(thumbnailFrame)
                    }
                }
        )
        .accessibilityAddTraits(isEditing && isSelected ? .isSelected : [])
    }

    private var checkboxTransition: AnyTransition {
        reduceMotion ? .opacity : .move(edge: .leading).combined(with: .opacity)
    }

    private var labels: some View {
        VStack(alignment: .leading, spacing: Theme.spacing.xxs) {
            Text(verbatim: Self.displayName(for: file))
                .font(.system(
                    size: SettingsLayout.storageCategoryFontSize,
                    weight: .medium,
                    design: .rounded
                ))
                .foregroundStyle(Theme.colors.text)
                .lineLimit(1)
            Text(Self.statusText(for: file))
                .font(.system(
                    size: SettingsLayout.captionFontSize,
                    weight: .medium,
                    design: .rounded
                ))
                .foregroundStyle(Theme.colors.secondaryText)
        }
    }

    private var size: some View {
        Text(StorageUsage.format(file.size))
            .font(.system(size: SettingsLayout.valueFontSize, weight: .regular, design: .rounded))
            .foregroundStyle(Theme.colors.secondaryText)
            .lineLimit(1)
    }

    static func displayName(for file: MediaFile) -> String {
        if let name = file.attachment?.name.trimmingCharacters(in: .whitespacesAndNewlines),
           !name.isEmpty
        {
            return name
        }
        if let meta = file.meta?.trimmingCharacters(in: .whitespacesAndNewlines), !meta.isEmpty {
            return meta
        }
        return String(format: String(localized: "File %lld"), file.id)
    }

    static func iconName(for attachment: MediaAttachment?) -> String {
        switch attachment?.kind {
        case "voice": "waveform"
        case "image", "video": "cloud"
        default: "doc.on.doc"
        }
    }

    static func statusText(for file: MediaFile) -> LocalizedStringKey {
        file.confirmedAt == nil ? "Pending" : "Uploaded"
    }
}
