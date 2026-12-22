//
//  RootView.swift
//  Bloom
//
//  Created by Аскольд on 14.08.2026.
//

import BloomCore
import SwiftUI

struct RootView: View {
    @Environment(AppState.self) private var appState
    @Environment(BloomManager.self) private var bloomManager
    @Environment(NetworkMonitor.self) private var networkMonitor
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    @AppStorage(AppearanceMode.storageKey) private var appearanceModeRaw = AppearanceMode.system.rawValue
    @AppStorage(AppAccent.storageKey) private var accentRaw = AppAccent.blue.rawValue

    private var accent: AppAccent {
        AppAccent(rawValue: accentRaw) ?? .blue
    }

    private var rootTransition: AnyTransition {
        reduceMotion ? .opacity : .opacity.combined(with: .blur(radius: 10))
    }

    var body: some View {
        ZStack {
            switch bloomManager.startup {
            case .starting:
                ProgressView()
            case .failed:
                StartupFailureView(detail: bloomManager.startupError) {
                    Task { await bloomManager.start() }
                }
            case .ready:
                root
            }
        }
        .accentColor(accent.color)
        .tint(accent.color)
        .onAppear {
            #if DEBUG
                let arguments = ProcessInfo.processInfo.arguments
                if arguments.contains("-DebugOverlay") || !arguments.contains("-NoDebugOverlay") {
                    DebugOverlayWindow.shared.show(bloomRootMemory: { await bloomManager.bloomRootMemory() })
                }
                if arguments.contains(where: { $0.hasPrefix("-OpenMock") }) {
                    if arguments.contains("-OpenMockSettings"), bloomManager.currentUser == nil {
                        bloomManager.setupSession(user: MockData.me)
                    }
                    appState.authenticate()
                }
            #endif
            WindowAppearance.apply(
                AppearanceMode(rawValue: appearanceModeRaw) ?? .system,
                animated: false,
                reduceMotion: reduceMotion
            )
        }
        .onChange(of: appearanceModeRaw) { _, raw in
            WindowAppearance.apply(
                AppearanceMode(rawValue: raw) ?? .system,
                animated: true,
                reduceMotion: reduceMotion
            )
        }
        .onChange(of: bloomManager.hasRestoredSession, initial: true) { _, restored in
            if restored {
                appState.authenticate()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background {
                bloomManager.freeMemory()
            }
        }
        .onChange(of: networkMonitor.networkChangeCount) { _, _ in
            guard networkMonitor.isOnline else { return }
            bloomManager.reconnectConnection()
        }
    }

    @ViewBuilder
    private var root: some View {
        switch appState.root {
        case .auth:
            AuthFlow()
                .transition(rootTransition)

        case .main:
            ContentView()
                .transition(rootTransition)
        }
    }
}
