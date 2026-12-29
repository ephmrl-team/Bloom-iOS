//
//  QRCodeImageGenerator.swift
//  Bloom
//

import UIKit

/// The rendered QR card artwork.
struct QRCodeArtwork: @unchecked Sendable {
    let image: UIImage
}

/// Draws the Bloom QR style: dense round modules, circular finder patterns and a clear centre
/// for the logo. Rendering runs off the main actor and is cached by payload.
@MainActor
enum QRCodeImageGenerator {
    private nonisolated static let side: CGFloat = 1200
    private nonisolated static let margin: CGFloat = 0
    private nonisolated static let clearFraction = Theme.qrCode.centerBlockSize / Theme.qrCode.referenceQRSize
    private nonisolated static let cacheLimit = 2
    private static var cache: [String: QRCodeArtwork] = [:]
    private static var order: [String] = []
    private static var pending: Set<String> = []

    static func cachedArtwork(for text: String) -> QRCodeArtwork? {
        cache[text]
    }

    static func prewarm(for text: String) {
        guard cache[text] == nil, !pending.contains(text) else { return }
        pending.insert(text)
        Task {
            _ = await artwork(for: text)
            pending.remove(text)
        }
    }

    static func artwork(for text: String) async -> QRCodeArtwork? {
        if let cached = cache[text] {
            return cached
        }
        let rendered = await Task.detached(priority: .userInitiated) {
            render(text: text)
        }.value
        guard let rendered else { return nil }
        cache[text] = rendered
        order.append(text)
        if order.count > cacheLimit {
            cache[order.removeFirst()] = nil
        }
        return rendered
    }

    private nonisolated static func render(text: String) -> QRCodeArtwork? {
        guard let matrix = QRCodeMatrix.modules(for: text) else { return nil }
        let count = matrix.count
        let unit = side / (CGFloat(count) + margin * 2)
        guard let image = drawQR(matrix, count: count, unit: unit) else { return nil }
        return QRCodeArtwork(image: UIImage(cgImage: image))
    }

    private nonisolated static func makeContext() -> CGContext? {
        guard let context = CGContext(
            data: nil,
            width: Int(side),
            height: Int(side),
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: side, height: side))
        context.setShouldAntialias(true)
        context.setAllowsAntialiasing(true)
        return context
    }

    private nonisolated static func drawQR(
        _ matrix: [[Bool]],
        count: Int,
        unit: CGFloat
    ) -> CGImage? {
        guard let context = makeContext() else { return nil }
        drawModules(matrix, count: count, unit: unit, in: context)
        drawFinders(count: count, unit: unit, in: context)
        return context.makeImage()
    }

    private nonisolated static func drawModules(
        _ matrix: [[Bool]],
        count: Int,
        unit: CGFloat,
        in context: CGContext
    ) {
        let total = CGFloat(count) + margin * 2
        let center = total / 2
        let clearRadius = total * clearFraction / 2
        let radius = unit * 0.46
        context.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
        for row in 0 ..< count {
            for column in 0 ..< count where matrix[row][column] {
                let moduleX = margin + CGFloat(column) + 0.5
                let moduleY = margin + CGFloat(row) + 0.5
                guard !isFinderModule(row: row, column: column, count: count),
                      hypot(moduleX - center, moduleY - center) >= clearRadius
                else { continue }
                let dotCenter = CGPoint(x: moduleX * unit, y: side - moduleY * unit)
                context.fillEllipse(in: circleRect(center: dotCenter, radius: radius))
            }
        }
    }

    private nonisolated static func drawFinders(count: Int, unit: CGFloat, in context: CGContext) {
        let positions = [
            CGPoint(x: 3.5, y: 3.5),
            CGPoint(x: CGFloat(count) - 3.5, y: 3.5),
            CGPoint(x: 3.5, y: CGFloat(count) - 3.5),
        ]
        let black = CGColor(red: 0, green: 0, blue: 0, alpha: 1)
        context.setStrokeColor(black)
        context.setFillColor(black)
        context.setLineWidth(unit)
        for position in positions {
            let center = CGPoint(
                x: (margin + position.x) * unit,
                y: side - (margin + position.y) * unit
            )
            context.strokeEllipse(in: circleRect(center: center, radius: unit * 3))
            context.fillEllipse(in: circleRect(center: center, radius: unit * 1.5))
        }
    }

    private nonisolated static func circleRect(center: CGPoint, radius: CGFloat) -> CGRect {
        CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
    }

    private nonisolated static func isFinderModule(row: Int, column: Int, count: Int) -> Bool {
        let top = row < 7
        let bottom = row >= count - 7
        let left = column < 7
        let right = column >= count - 7
        return (top && left) || (top && right) || (bottom && left)
    }
}
