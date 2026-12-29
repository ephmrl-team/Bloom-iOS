//
//  QRCodeMyCodeView.swift
//  Bloom
//

import SwiftUI

/// The user's QR card with a top-left gradient reveal and the username underneath.
struct QRCodeMyCodeView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var revealProgress: CGFloat = 0

    let username: String
    let artwork: QRCodeArtwork?

    var body: some View {
        VStack(spacing: Theme.qrCode.usernameSpacing) {
            QRCodeCardView(artwork: artwork, revealProgress: revealProgress)
            Text(verbatim: "@\(username)")
                .font(.system(size: Theme.qrCode.usernameFontSize, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.colors.white)
        }
        .padding(.horizontal, Theme.qrCode.cardHorizontalPadding)
        .task(id: artwork != nil) {
            await runReveal()
        }
    }

    private func runReveal() async {
        guard artwork != nil else { return }
        revealProgress = 0
        guard !reduceMotion else {
            revealProgress = 1
            return
        }
        try? await Task.sleep(for: .milliseconds(Theme.qrCode.revealDelayMilliseconds))
        guard !Task.isCancelled else { return }
        withAnimation(.smooth(duration: Theme.qrCode.revealDuration)) {
            revealProgress = 1
        }
    }
}

private struct QRCodeCardView: View {
    let artwork: QRCodeArtwork?
    let revealProgress: CGFloat

    var body: some View {
        ZStack {
            Theme.colors.white
            if let artwork {
                GeometryReader { proxy in
                    cardContent(artwork: artwork, size: proxy.size)
                }
            } else {
                Image("qrcode")
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(Theme.colors.secondaryText)
                    .frame(width: 160, height: 160)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: Theme.qrCode.cardRadius, style: .continuous))
        .accessibilityElement()
        .accessibilityLabel("QR code")
    }

    private func cardContent(artwork: QRCodeArtwork, size: CGSize) -> some View {
        let side = min(size.width, size.height)
        let qrSide = side - Theme.qrCode.cardInset * 2
        let logoSize = qrSide * Theme.qrCode.centerLogoSize / Theme.qrCode.referenceQRSize
        return ZStack {
            Image(uiImage: artwork.image)
                .interpolation(.high)
                .resizable()
                .scaledToFit()
                .padding(Theme.qrCode.cardInset)
                .mask { GradientRevealMask(progress: revealProgress) }
            logoLayer(logoSize: logoSize)
        }
        .frame(width: size.width, height: size.height)
    }

    private func logoLayer(logoSize: CGFloat) -> some View {
        Image("logo")
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .foregroundStyle(Theme.colors.black)
            .frame(width: logoSize, height: logoSize)
            .opacity(min(revealProgress * 1.35, 1))
    }
}

/// Animatable diagonal mask: reveals from the top-left corner with a soft gradient edge.
private struct GradientRevealMask: View, Animatable {
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let sweep = min(progress * 1.4, 1)
        if sweep >= 1 {
            Rectangle().fill(.black)
        } else if progress <= 0 {
            Color.clear
        } else {
            LinearGradient(
                stops: [
                    .init(color: .black, location: 0),
                    .init(color: .black, location: max(sweep - 0.35, 0)),
                    .init(color: .clear, location: sweep),
                    .init(color: .clear, location: 1),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }
}
