//
//  BloomRootLogExportRow.swift
//  Bloom
//

import BloomCore
import SwiftUI

/// Shares the log file written by BloomRoot for support diagnostics.
struct BloomRootLogExportRow: View {
    @Environment(BloomManager.self) private var bloomManager
    @State private var isUnavailable = false

    var body: some View {
        Group {
            if let url = bloomManager.bloomRootLogURL() {
                ShareLink(item: url) {
                    row
                }
                .buttonStyle(.plain)
            } else {
                Button {
                    isUnavailable = true
                } label: {
                    row
                }
                .buttonStyle(.plain)
            }
        }
        .accessibilityIdentifier("downloadBloomRootLogButton")
        .alert("Bloom Root log is unavailable.", isPresented: $isUnavailable) {
            Button("OK", role: .cancel) {}
        }
    }

    private var row: some View {
        SettingsRowView(title: "Download Bloom Root Log") {
            SettingsChevron()
        }
        .padding(.vertical, SettingsLayout.rowVerticalInset)
        .padding(.horizontal, SettingsLayout.rowHorizontalInset)
    }
}
