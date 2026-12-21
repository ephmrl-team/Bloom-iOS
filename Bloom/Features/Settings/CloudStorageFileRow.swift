//
//  CloudStorageFileRow.swift
//  Bloom
//

import BloomCore
import SwiftUI

/// One cloud media file row with its size and delete action.
struct CloudStorageFileRow: View {
    let file: MediaFile
    let onDelete: () -> Void

    private var name: String {
        if let name = file.attachment?.name, !name.isEmpty {
            return name
        }
        if let meta = file.meta, !meta.isEmpty {
            return meta
        }
        return String(format: String(localized: "File %lld"), file.id)
    }

    private var icon: String {
        switch file.attachment?.kind {
        case "voice": "waveform"
        case "image", "video": "cloud"
        default: "doc.on.doc"
        }
    }

    var body: some View {
        HStack(spacing: Theme.spacing.md) {
            SettingsIconBadge(icon: icon, tint: .blue)

            VStack(alignment: .leading, spacing: Theme.spacing.xxs) {
                Text(verbatim: name)
                    .font(.system(
                        size: SettingsLayout.storageCategoryFontSize,
                        weight: .medium,
                        design: .rounded
                    ))
                    .foregroundStyle(Theme.colors.text)
                    .lineLimit(1)

                Text(file.confirmedAt == nil ? LocalizedStringKey("Pending") : LocalizedStringKey("Uploaded"))
                    .font(.system(size: SettingsLayout.captionFontSize, weight: .medium, design: .rounded))
                    .foregroundStyle(Theme.colors.secondaryText)
            }

            Spacer(minLength: Theme.spacing.sm)

            Text(StorageUsage.format(file.size))
                .font(.system(size: SettingsLayout.valueFontSize, weight: .regular, design: .rounded))
                .foregroundStyle(Theme.colors.secondaryText)
                .lineLimit(1)

            Button(action: onDelete) {
                Image("x.circle")
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 22, height: 22)
                    .foregroundStyle(Theme.colors.red)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Delete")
        }
        .padding(.horizontal, SettingsLayout.rowHorizontalInset)
        .frame(minHeight: SettingsLayout.keyRowHeight)
    }
}
