//
//  ChatVoiceWaveformView+Drawing.swift
//  Bloom
//

import UIKit

extension ChatVoiceWaveformView {
    func drawBars(in context: CGContext, path: CGPath, size: CGSize) {
        let base = baseColor.resolvedColor(with: traitCollection)
        let played = playedColor.resolvedColor(with: traitCollection)
        context.saveGState()
        context.addPath(path)
        context.setFillColor(base.cgColor)
        context.fillPath()
        let position = displayedProgress * Double(cachedCount)
        let fullCount = min(cachedCount, max(0, Int(position)))
        if fullCount > 0 {
            fillFullBars(in: context, path: path, played: played, count: fullCount)
        }
        if fullCount < cachedCount, position > Double(fullCount) {
            fillPartialBar(in: context, path: path, played: played, position: position)
        }
        context.restoreGState()
    }

    private func fillFullBars(in context: CGContext, path: CGPath, played: UIColor, count: Int) {
        let width = CGFloat(count - 1) * cachedStep + barWidth
        context.saveGState()
        context.clip(to: CGRect(x: 0, y: 0, width: width, height: bounds.height))
        context.addPath(path)
        context.setFillColor(played.cgColor)
        context.fillPath()
        context.restoreGState()
    }

    private func fillPartialBar(in context: CGContext, path: CGPath, played: UIColor, position: Double) {
        let index = Int(position)
        let fraction = CGFloat(min(max(position - Double(index), 0), 1))
        let barX = CGFloat(index) * cachedStep
        context.saveGState()
        context.clip(to: CGRect(x: barX, y: 0, width: barWidth, height: bounds.height))
        context.addPath(path)
        context.setFillColor(played.withAlphaComponent(fraction).cgColor)
        context.fillPath()
        context.restoreGState()
    }

    func barPath(for size: CGSize) -> CGPath {
        if let cachedPath, cachedSize == size, cachedVersion == layoutVersion {
            return cachedPath
        }
        let count = max(1, Int((size.width + barSpacing) / (barWidth + barSpacing)))
        let values = Self.resample(samples, to: count)
        let step = count > 1 ? (size.width - barWidth) / CGFloat(count - 1) : 0
        let centerY = size.height / 2
        let path = CGMutablePath()
        for (index, value) in values.enumerated() {
            let height = max(minBarHeight, value * maxBarHeight)
            let barRect = CGRect(
                x: CGFloat(index) * step,
                y: centerY - height / 2,
                width: barWidth,
                height: height
            )
            path.addRoundedRect(in: barRect, cornerWidth: barWidth / 2, cornerHeight: barWidth / 2)
        }
        cachedSize = size
        cachedVersion = layoutVersion
        cachedCount = count
        cachedStep = step
        cachedPath = path
        return path
    }
}
