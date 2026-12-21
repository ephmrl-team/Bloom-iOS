//
//  SettingsView+Content.swift
//  Bloom
//

import BloomCore
import SwiftUI

extension SettingsView {
    @ViewBuilder
    var profileSection: some View {
        if let user = bloomManager.currentUser {
            SettingsCard {
                SettingsRowLink(route: .profile(id: user.id)) {
                    SettingsRowView(title: "My profile", coloredIcon: .profile) {
                        SettingsChevron()
                    }
                    .settingsCardRow()
                }
            }
        }
    }

    var securitySection: some View {
        SettingsCard {
            SettingsRowLink(route: .encryptionKeys) {
                SettingsRowView(title: "Encryption keys", coloredIcon: .keys) {
                    SettingsChevron()
                }
                .settingsCardRow()
            }
            SettingsCardDivider()
            SettingsRowLink(route: .recoveryPhrase) {
                SettingsRowView(title: "Recovery phrase", coloredIcon: .recovery) {
                    SettingsChevron()
                }
                .settingsCardRow()
            }
        }
    }

    var applicationSection: some View {
        SettingsCard {
            SettingsNotificationsRow()
            SettingsCardDivider()
            SettingsRowLink(route: .appearance) {
                SettingsRowView(title: "Appearance", coloredIcon: .appearance) {
                    SettingsRowValue(value: appearanceMode.title)
                }
                .settingsCardRow()
            }
            SettingsCardDivider()
            SettingsLanguageRow()
        }
    }

    var storageSection: some View {
        SettingsCard {
            SettingsStorageRow()
        }
    }

    var serverSection: some View {
        SettingsCard {
            SettingsServerStatusRow(monitor: serverMonitor)
        }
    }

    var aboutSection: some View {
        SettingsCard {
            SettingsRowLink(route: .about) {
                SettingsRowView(title: "About app", icon: "GiantLogo", tint: .gray, fullColorIcon: true) {
                    SettingsChevron()
                }
                .settingsCardRow()
            }
        }
    }

    @ViewBuilder
    var editProfileDestination: some View {
        if let user = bloomManager.currentUser {
            ProfileEditView(user: user)
        }
    }

    @ViewBuilder
    func destination(for route: SettingsRoute) -> some View {
        switch route {
        case let .profile(id):
            ProfileView(userID: id, fingerprintDestination: .settings)
        case let .fingerprint(id):
            FingerprintVerifyView(userID: id)
        case .recoveryPhrase:
            SettingsRecoveryPhraseView()
        case .encryptionKeys:
            SettingsEncryptionKeysView()
        case .appearance:
            SettingsAppearanceView()
        case .about:
            SettingsAboutView()
        case .storage, .cloudStorage, .localCache, .serverStatus:
            storageDestination(for: route)
        }
    }

    @ViewBuilder
    func storageDestination(for route: SettingsRoute) -> some View {
        switch route {
        case .storage:
            SettingsStorageView()
        case .cloudStorage:
            CloudStorageView()
        case .localCache:
            LocalCacheView()
        case .serverStatus:
            ServerStatusView(monitor: serverMonitor)
        default:
            EmptyView()
        }
    }
}
