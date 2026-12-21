//
//  SettingsQRCodeSheet.swift
//  Bloom
//

import CoreImage.CIFilterBuiltins
import SwiftUI
import UIKit

/// A simple QR sheet with the user's @username, generated locally without any new permission.
struct SettingsQRCodeSheet: View {
    let username: String

    @Environment(\.dismiss) private var dismiss

    private let image: UIImage?

    init(username: String) {
        self.username = username
        image = Self.makeImage(text: "@\(username)")
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: Theme.spacing.xxl) {
                if let image {
                    Image(uiImage: image)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 240, height: 240)
                        .padding(Theme.spacing.xl)
                        .background(
                            Theme.colors.white,
                            in: RoundedRectangle(cornerRadius: Theme.radius.xl, style: .continuous)
                        )
                        .accessibilityLabel("QR code")
                } else {
                    Image("qrcode")
                        .renderingMode(.template)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 160, height: 160)
                        .foregroundStyle(Theme.colors.secondaryText)
                }

                VStack(spacing: Theme.spacing.xs) {
                    Text(verbatim: "@\(username)")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.colors.text)

                    Text("Scan this code to find me on Bloom.")
                        .font(.system(size: SettingsLayout.captionFontSize, weight: .medium, design: .rounded))
                        .foregroundStyle(Theme.colors.secondaryText)
                        .multilineTextAlignment(.center)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, Theme.spacing.lg)
            .padding(.top, SettingsLayout.topContentMargin)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.colors.settingsBackground)
            .toolbarTitle("QR code")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .font(.system(size: Theme.toolbarTitle.fontSize, weight: .medium, design: .rounded))
                }
            }
        }
    }

    private static func makeImage(text: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        let context = CIContext()
        guard let cgImage = context.createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}
