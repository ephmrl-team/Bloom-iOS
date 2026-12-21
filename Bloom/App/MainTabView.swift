//
//  MainTabView.swift
//  Bloom
//

import BloomCore
import SwiftUI
import UIKit

struct MainTabView: View {
    @Environment(Router.self) private var router
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Namespace private var profileZoom
    @State private var serverMonitor = ServerStatusMonitor(
        apiVersion: BloomManager.bloomRootVersion,
        historyLimit: SettingsLayout.serverHistoryLimit
    )

    /// DEBUG probes: open Settings destinations directly so they can be screenshotted on the device.
    private static var debugArguments: [String] {
        #if DEBUG
            ProcessInfo.processInfo.arguments
        #else
            []
        #endif
    }

    private static var opensSettingsProbe: Bool {
        debugArguments.contains("-OpenMockSettings")
    }

    private static var opensStorageProbe: Bool {
        debugArguments.contains("-OpenMockStorage")
    }

    private static var opensLocalCacheProbe: Bool {
        debugArguments.contains("-OpenMockLocalCache")
    }

    private static var opensCloudStorageProbe: Bool {
        debugArguments.contains("-OpenMockCloudStorage")
    }

    private static var opensServerStatusProbe: Bool {
        debugArguments.contains("-OpenMockServerStatus")
    }

    private static var opensAnySettingsProbe: Bool {
        opensSettingsProbe || opensStorageProbe || opensLocalCacheProbe || opensCloudStorageProbe
            || opensServerStatusProbe
    }

    var body: some View {
        @Bindable var router = router

        TabView(selection: $router.selectedTab) {
            NavigationStack(path: $router.path) {
                ChatListView()
                    .navigationDestination(for: Route.self) { route in
                        switch route {
                        case .chatList:
                            ChatListView()
                        case let .chat(id):
                            ChatView(chatId: id, profileZoom: profileZoom)
                        case let .profile(id):
                            ProfileView(userID: id, fingerprintDestination: .chat)
                                .navigationTransition(.zoom(sourceID: id, in: profileZoom))
                        case let .fingerprint(userID):
                            FingerprintVerifyView(userID: userID)
                        }
                    }
            }
            .toolbar(router.path.isEmpty ? .visible : .hidden, for: .tabBar)
            .animation(reduceMotion ? nil : .smooth(duration: 0.235), value: router.path.isEmpty)
            .tabItem {
                tabIcon("chat.bubbles", label: "Chats")
            }
            .tag(AppTab.chats)

            NavigationStack {
                if Self.opensStorageProbe {
                    SettingsStorageView()
                } else if Self.opensLocalCacheProbe {
                    LocalCacheView()
                } else if Self.opensCloudStorageProbe {
                    CloudStorageView()
                } else if Self.opensServerStatusProbe {
                    ServerStatusView(monitor: serverMonitor)
                } else {
                    SettingsView()
                }
            }
            .tabItem {
                tabIcon("gear", label: "Settings")
            }
            .tag(AppTab.settings)
        }
        .tint(Theme.colors.primary)
        .onAppear {
            if Self.opensAnySettingsProbe {
                router.selectedTab = .settings
            }
        }
    }

    /// Icons only, 32 pt: the tab bar carries no labels.
    private func tabIcon(_ name: String, label: LocalizedStringKey) -> some View {
        Image(uiImage: Self.tabImages[name] ?? Self.renderTabImage(name))
            .accessibilityLabel(label)
    }

    /// A tab item draws its image at the natural size, so each icon is rendered at 32 pt once:
    /// `body` runs on every state change and rebuilding these bitmaps there costs a full redraw.
    private static let tabImages: [String: UIImage] = ["chat.bubbles", "gear"].reduce(into: [String: UIImage]()) {
        $0[$1] = renderTabImage($1)
    }

    private static func renderTabImage(_ name: String) -> UIImage {
        let size = CGSize(width: 32, height: 32)
        let image = UIGraphicsImageRenderer(size: size).image { _ in
            UIImage(named: name)?.draw(in: CGRect(origin: .zero, size: size))
        }
        return image.withRenderingMode(.alwaysTemplate)
    }
}

#if DEBUG
    #Preview {
        MainTabView()
            .environment(Router())
            .environment(AppState())
            .environment(BloomManager(backend: MockAPI()))
    }
#endif
