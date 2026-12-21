//
//  ServerStatusChart.swift
//  Bloom
//

import SwiftUI

/// The ping history chart on the Server status screen.
struct ServerStatusChart: View {
    let samples: [Int?]

    var body: some View {
        ServerStatusBars(samples: samples)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Latest ping")
            .accessibilityValue(latestValue)
    }

    private var latestValue: String {
        guard let latest = samples.last ?? nil else {
            return String(localized: "No data")
        }
        return "\(latest) ms"
    }
}
