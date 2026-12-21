//
//  SettingsStorageRow.swift
//  Bloom
//

import BloomCore
import SwiftUI

/// The row shows the preferred storage size and refreshes after returning from the storage hub.
struct SettingsStorageRow: View {
    @Environment(BloomManager.self) private var bloomManager
    @AppStorage(PreferredStorage.storageKey) private var preferredRaw = PreferredStorage.cloud.rawValue

    @State private var usage: StorageUsage?
    @State private var quota: MediaQuota?

    private var preferred: PreferredStorage {
        PreferredStorage(rawValue: preferredRaw) ?? .cloud
    }

    private var value: String {
        switch preferred {
        case .cloud:
            guard let quota else { return "—" }
            return StorageUsage.format(quota.total.used)
        case .local:
            return usage?.formattedTotal ?? StorageUsage.format(0)
        }
    }

    var body: some View {
        SettingsRowLink(route: .storage) {
            SettingsRowView(title: "Storage & cache", coloredIcon: .storage) {
                SettingsRowValue(value: value)
            }
            .settingsCardRow()
        }
        .task(id: preferredRaw) {
            usage = await StorageUsageReader.read()
            quota = await bloomManager.mediaQuota()
        }
    }
}
