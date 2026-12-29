//
//  QRCodeScanOverlay.swift
//  Bloom
//

import SwiftUI

enum QRCodeScanState: Equatable {
    case idle
    case tracking
    case failure
}

/// Scanner brackets, translucent veil and caption. The frame follows a detected QR code by
/// changing only its scale and position.
struct QRCodeScanOverlay: View {
    let state: QRCodeScanState
    let tracking: QRCodeTrackingModel

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shakeProgress: CGFloat = 0

    var body: some View {
        let trackingRect = tracking.rect
        GeometryReader { proxy in
            let layout = ScanLayout(size: proxy.size, trackingRect: trackingRect)
            ZStack {
                scanFrame(layout: layout)
                caption(layout: layout, width: proxy.size.width)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .modifier(ShakeEffect(progress: shakeProgress))
            .animation(.smooth(duration: Theme.qrCode.scanTrackAnimationDuration), value: layout.center)
            .animation(.smooth(duration: Theme.qrCode.scanScaleAnimationDuration), value: layout.scale)
        }
        .onChange(of: state) { _, newState in
            if newState == .failure, !reduceMotion {
                shakeProgress = 0
                withAnimation(.smooth(duration: 0.4)) {
                    shakeProgress = 1
                }
            } else if newState != .failure {
                shakeProgress = 0
            }
        }
    }

    private func scanFrame(layout: ScanLayout) -> some View {
        let color = state == .failure ? Theme.colors.red : Theme.colors.white
        let side = layout.defaultSide
        return ZStack {
            RoundedRectangle(
                cornerRadius: Theme.qrCode.bracketCorner,
                style: .continuous
            )
            .fill(color.opacity(Theme.qrCode.scanVeilOpacity))
            .frame(width: side, height: side)

            QRCodeScanBrackets()
                .stroke(
                    color,
                    style: StrokeStyle(
                        lineWidth: Theme.qrCode.bracketLineWidth,
                        lineCap: .round,
                        lineJoin: .round
                    )
                )
                .frame(width: side, height: side)
                .accessibilityHidden(true)
        }
        .scaleEffect(layout.scale)
        .position(layout.center)
    }

    private func caption(layout: ScanLayout, width: CGFloat) -> some View {
        let bottom = layout.defaultCenter.y + layout.defaultSide / 2
        return Text("Scan an user's code or to connect another device")
            .font(.system(size: Theme.qrCode.scanCaptionFontSize, weight: .semibold, design: .rounded))
            .foregroundStyle(Theme.colors.white)
            .multilineTextAlignment(.center)
            .lineSpacing(Theme.spacing.xxs)
            .frame(width: max(width - Theme.spacing.xxxl * 2, 0))
            .position(x: width / 2, y: bottom + Theme.spacing.xl + 24)
    }
}

private struct ScanLayout {
    let defaultSide: CGFloat
    let defaultCenter: CGPoint
    let center: CGPoint
    let scale: CGFloat

    init(size: CGSize, trackingRect: CGRect?) {
        let side = max(size.width - Theme.qrCode.scanHorizontalPadding * 2, 1)
        let defaultCenter = CGPoint(x: size.width / 2, y: size.height * 0.44)
        defaultSide = side
        self.defaultCenter = defaultCenter
        if let rect = trackingRect,
           rect.width > 8, rect.height > 8,
           rect.minX.isFinite, rect.midX.isFinite, rect.width.isFinite, rect.height.isFinite
        {
            center = CGPoint(x: rect.midX, y: rect.midY)
            scale = min(max(max(rect.width, rect.height) / side, 0.35), 1.6)
        } else {
            center = defaultCenter
            scale = 1
        }
    }
}

private struct ShakeEffect: GeometryEffect {
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let translation = sin(progress * .pi * 4) * 8 * (1 - progress)
        return ProjectionTransform(CGAffineTransform(translationX: translation, y: 0))
    }
}

private struct QRCodeScanBrackets: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let leg = Theme.qrCode.bracketLeg
        let radius = Theme.qrCode.bracketCorner
        addTopLeft(to: &path, in: rect, leg: leg, radius: radius)
        addTopRight(to: &path, in: rect, leg: leg, radius: radius)
        addBottomRight(to: &path, in: rect, leg: leg, radius: radius)
        addBottomLeft(to: &path, in: rect, leg: leg, radius: radius)
        return path
    }

    private func addTopLeft(to path: inout Path, in rect: CGRect, leg: CGFloat, radius: CGFloat) {
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + leg))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + radius))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + radius, y: rect.minY),
            control: CGPoint(x: rect.minX, y: rect.minY)
        )
        path.addLine(to: CGPoint(x: rect.minX + leg, y: rect.minY))
    }

    private func addTopRight(to path: inout Path, in rect: CGRect, leg: CGFloat, radius: CGFloat) {
        path.move(to: CGPoint(x: rect.maxX - leg, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - radius, y: rect.minY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY + radius),
            control: CGPoint(x: rect.maxX, y: rect.minY)
        )
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + leg))
    }

    private func addBottomRight(to path: inout Path, in rect: CGRect, leg: CGFloat, radius: CGFloat) {
        path.move(to: CGPoint(x: rect.maxX, y: rect.maxY - leg))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - radius))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX - radius, y: rect.maxY),
            control: CGPoint(x: rect.maxX, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.maxX - leg, y: rect.maxY))
    }

    private func addBottomLeft(to path: inout Path, in rect: CGRect, leg: CGFloat, radius: CGFloat) {
        path.move(to: CGPoint(x: rect.minX + leg, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + radius, y: rect.maxY))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX, y: rect.maxY - radius),
            control: CGPoint(x: rect.minX, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - leg))
    }
}
