//
//  SettingsStorageView.swift
//  Bloom
//

import BloomCore
import SwiftUI

/// Storage & cache hub: cloud and local totals, plus which size the main Settings row shows.
struct SettingsStorageView: View {
    @Environment(BloomManager.self) private var bloomManager
    @AppStorage(PreferredStorage.storageKey) private var preferredRaw = PreferredStorage.cloud.rawValue

    @State private var usage: StorageUsage?
    @State private var quota: MediaQuota?

    private var preferred: PreferredStorage {
        PreferredStorage(rawValue: preferredRaw) ?? .cloud
    }

    private var cloudValue: String {
        guard let quota else { return "—" }
        return StorageUsage.format(quota.total.used)
    }

    private var localValue: String {
        guard let usage else { return StorageUsage.format(0) }
        return usage.formattedTotal
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                SettingsCard {
                    SettingsRowLink(route: .cloudStorage) {
                        SettingsRowView(title: "Cloud storage", coloredIcon: .cloud) {
                            SettingsRowValue(value: cloudValue)
                        }
                        .settingsCardRow()
                    }
                    SettingsCardDivider()
                    SettingsRowLink(route: .localCache) {
                        SettingsRowView(title: "Local cache", coloredIcon: .storage) {
                            SettingsRowValue(value: localValue)
                        }
                        .settingsCardRow()
                    }
                }

                SettingsCard {
                    preferredStorageMenu
                }
                .padding(.top, SettingsLayout.sectionSpacing)

                Text("Preferred storage size will be displayed on settings screen first")
                    .font(.system(size: SettingsLayout.captionFontSize, weight: .medium, design: .rounded))
                    .foregroundStyle(Theme.colors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, SettingsLayout.captionInset)
                    .padding(.top, SettingsLayout.captionSpacing)
            }
            .padding(.horizontal, Theme.spacing.lg)
            .padding(.vertical, SettingsLayout.topContentMargin)
        }
        .scrollIndicators(.hidden)
        .background(Theme.colors.settingsBackground)
        .scrollEdgeEffectHidden(true, for: .all)
        .toolbarTitle("Storage & cache")
        .topVariableBlur(color: Theme.colors.settingsBackground)
        .task { await reload() }
    }

    private var preferredStorageMenu: some View {
        Menu {
            ForEach(PreferredStorage.allCases) { option in
                Button {
                    preferredRaw = option.rawValue
                } label: {
                    if option == preferred {
                        Label(option.title, image: "checkmark")
                    } else {
                        Text(option.title)
                    }
                }
            }
        } label: {
            HStack(spacing: SettingsLayout.rowIconSpacing) {
                Text("Preferred storage")
                    .font(.system(size: SettingsLayout.rowFontSize, weight: .medium, design: .rounded))
                    .foregroundStyle(Theme.colors.text)
                    .lineLimit(1)

                Spacer(minLength: Theme.spacing.micro)

                HStack(spacing: SettingsLayout.menuChevronSpacing) {
                    Text(preferred.title)
                        .font(.system(
                            size: SettingsLayout.valueFontSize,
                            weight: .regular,
                            design: .rounded
                        ))
                        .foregroundStyle(Theme.colors.secondaryText)

                    Image("chevron.up.chevron.down")
                        .renderingMode(.template)
                        .resizable()
                        .scaledToFit()
                        .frame(width: SettingsLayout.chevronSize, height: SettingsLayout.chevronSize)
                        .foregroundStyle(Theme.colors.secondaryText)
                }
            }
            .contentShape(Rectangle())
            .settingsCardRow()
            .frame(minHeight: SettingsLayout.actionButtonHeight)
        }
        .buttonStyle(.plain)
    }

    private func reload() async {
        usage = await StorageUsageReader.read()
        quota = await bloomManager.mediaQuota()
    }
}

#if DEBUG
    #Preview {
        NavigationStack {
            SettingsStorageView()
        }
        .environment(BloomManager(backend: MockAPI()))
    }
#endif
