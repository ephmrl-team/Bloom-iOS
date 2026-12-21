//
//  ServerStatusChart.swift
//  Bloom
//

import SwiftUI

/// The ping history chart on the Server status screen.
struct ServerStatusChart: View {
    let samples: [Int?]

    private var visibleSamples: [Int?] {
        Array(samples.suffix(SettingsLayout.serverBarSlots))
    }

    private var maximum: Int {
        max(visibleSamples.compactMap { $0 }.max() ?? 0, 100)
    }

    var body: some View {
        VStack(spacing: Theme.spacing.sm) {
            GeometryReader { proxy in
                HStack(alignment: .bottom, spacing: SettingsLayout.serverBarSpacing) {
                    ForEach(0 ..< SettingsLayout.serverBarSlots, id: \.self) { index in
                        slot(index, height: proxy.size.height)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            }
            .frame(height: SettingsLayout.serverChartHeight)

            axis
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Latest ping")
        .accessibilityValue(latestValue)
    }

    private var axis: some View {
        HStack(spacing: 0) {
            ForEach(0 ..< 5, id: \.self) { index in
                Rectangle()
                    .fill(Theme.colors.border)
                    .frame(width: 1, height: 4)
                if index < 4 {
                    Spacer(minLength: 0)
                }
            }
        }
    }

    private func slot(_ index: Int, height: CGFloat) -> some View {
        let sampleIndex = index - (SettingsLayout.serverBarSlots - visibleSamples.count)
        let latency = visibleSamples.indices.contains(sampleIndex) ? visibleSamples[sampleIndex] : nil

        return ZStack(alignment: .bottom) {
            Capsule()
                .fill(Theme.colors.primary.opacity(0.08))
                .frame(height: height)

            if let latency {
                Capsule()
                    .fill(Theme.colors.primary)
                    .frame(height: barHeight(latency, available: height))
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func barHeight(_ latency: Int, available: CGFloat) -> CGFloat {
        let ratio = min(max(Double(latency) / Double(maximum), 0), 1)
        return max(CGFloat(ratio) * available, SettingsLayout.serverBarRadius * 2)
    }

    private var latestValue: String {
        guard let latest = samples.last ?? nil else {
            return String(localized: "No data")
        }
        return "\(latest) ms"
    }
}
