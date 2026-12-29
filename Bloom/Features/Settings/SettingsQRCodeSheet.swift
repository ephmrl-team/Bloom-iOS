//
//  SettingsQRCodeSheet.swift
//  Bloom
//

import BloomCore
import BlurUIKit
import SwiftUI

/// Shared identity for the zoom transition from the Settings QR toolbar button to the QR page.
enum QRCodeTransition {
    static let id = "qrCode"
}

/// Full-screen QR page: live camera, blurred "My code" or scanner overlay, mode picker and
/// a glass close button.
struct SettingsQRCodeSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(BloomManager.self) private var bloomManager
    @Environment(Router.self) private var router
    @State private var mode = QRCodeMode.myCode

    let username: String

    var body: some View {
        NavigationStack {
            QRCodeScreenLayer(
                mode: $mode,
                username: username,
                isActive: true,
                onScan: handleScan
            )
            .topVariableBlur(
                color: Theme.colors.black,
                dimmingAlpha: .constant(alpha: Theme.qrCode.topBlurDimming)
            )
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    closeButton
                }
                .sharedBackgroundVisibility(.hidden)
            }
            .accessibilityAction(.escape) { dismiss() }
        }
    }

    private var closeButton: some View {
        Button {
            dismiss()
        } label: {
            Image("x.mark")
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: Theme.qrCode.closeIconSize, height: Theme.qrCode.closeIconSize)
                .foregroundStyle(Theme.colors.white)
                .frame(width: Theme.qrCode.closeButtonSize, height: Theme.qrCode.closeButtonSize)
        }
        .buttonStyle(.plain)
        .glassEffect(.clear.tint(Theme.colors.black.opacity(0.5)).interactive(), in: .circle)
        .accessibilityLabel("Close")
    }

    private func handleScan(_ value: String) async -> Bool {
        guard mode == .scan,
              let scanned = QRCodePayload.username(from: value),
              let user = await bloomManager.user(username: scanned)
        else { return false }
        dismiss()
        router.selectedTab = .chats
        router.path = NavigationPath()
        router.push(.profile(id: user.id))
        return true
    }
}
