//
//  SettingsServerStatusRow.swift
//  Bloom
//

import BloomCore
import SwiftUI

/// The main Settings row showing the latest measured server latency.
struct SettingsServerStatusRow: View {
    let monitor: ServerStatusMonitor

    private var value: String {
        guard let latency = monitor.latestLatency else { return "—" }
        return "\(latency) ms"
    }

    var body: some View {
        SettingsRowLink(route: .serverStatus) {
            SettingsRowView(title: "Server status", coloredIcon: .server) {
                SettingsRowValue(value: value)
            }
            .settingsCardRow()
        }
        .task {
            if !monitor.hasChecked {
                await monitor.refresh()
            }
        }
    }
}
