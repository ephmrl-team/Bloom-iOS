//
//  QRCodeMatrix.swift
//  Bloom
//

import CoreImage.CIFilterBuiltins

/// Extracts the QR module matrix from CoreImage's generator output.
enum QRCodeMatrix {
    nonisolated static func modules(for text: String) -> [[Bool]]? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "L"
        guard let output = filter.outputImage else { return nil }
        let context = CIContext()
        guard let image = context.createCGImage(output, from: output.extent) else { return nil }
        return matrix(from: image)
    }

    private nonisolated static func matrix(from image: CGImage) -> [[Bool]]? {
        let width = image.width
        let height = image.height
        guard width == height else { return nil }
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        guard let bitmap = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        bitmap.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        let border = hasQuietBorder(pixels: pixels, width: width, height: height) ? 1 : 0
        let count = width - border * 2
        guard count > 0 else { return nil }
        var grid = [[Bool]](repeating: [Bool](repeating: false, count: count), count: count)
        for row in 0 ..< count {
            for column in 0 ..< count {
                let index = ((row + border) * width + column + border) * 4
                grid[row][column] = pixels[index] < 128
            }
        }
        return grid
    }

    private nonisolated static func hasQuietBorder(pixels: [UInt8], width: Int, height: Int) -> Bool {
        for column in 0 ..< width {
            let top = column * 4
            let bottom = ((height - 1) * width + column) * 4
            if pixels[top] < 128 || pixels[bottom] < 128 {
                return false
            }
        }
        for row in 0 ..< height {
            let left = row * width * 4
            let right = (row * width + width - 1) * 4
            if pixels[left] < 128 || pixels[right] < 128 {
                return false
            }
        }
        return true
    }
}
