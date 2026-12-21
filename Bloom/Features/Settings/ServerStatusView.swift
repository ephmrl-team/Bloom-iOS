//
//  ServerStatusView.swift
//  Bloom
//

import BloomCore
import SwiftUI

/// Shows the measured API latency, connection state and version information.
struct ServerStatusView: View {
    let monitor: ServerStatusMonitor

    @Environment(NetworkMonitor.self) private var networkMonitor
    @State private var connectionMonitor = ConnectionTypeMonitor()

    private var latestLatencyText: String {
        guard let latency = monitor.latestLatency else { return "—" }
        return "\(latency) ms"
    }

    private var statusValue: String {
        if monitor.isChecking && !monitor.hasChecked {
            return String(localized: "Checking")
        }
        guard monitor.hasChecked else {
            return String(localized: "Checking")
        }
        if let latency = monitor.latestLatency {
            return String(format: String(localized: "Working (%lld ms)"), latency)
        }
        return String(localized: "Unavailable")
    }

    private var connectionType: String {
        guard networkMonitor.isOnline else {
            return String(localized: "Offline")
        }
        guard connectionMonitor.isCellular else {
            return String(localized: "Internet")
        }
        guard let technology = connectionMonitor.radioTechnology else {
            return String(localized: "Cellular")
        }
        return String(format: String(localized: "Cellular (%@)"), technology)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                summaryCard

                Text("Server information")
                    .font(.system(size: SettingsLayout.rowFontSize, weight: .semibold, design: .rounded))
                    .foregroundStyle(Theme.colors.secondaryText)
                    .padding(.horizontal, SettingsLayout.captionInset)
                    .padding(.top, SettingsLayout.sectionSpacing)

                infoCard
                    .padding(.top, SettingsLayout.captionSpacing)
            }
            .padding(.horizontal, Theme.spacing.lg)
            .padding(.vertical, SettingsLayout.topContentMargin)
        }
        .scrollIndicators(.hidden)
        .background(Theme.colors.settingsBackground)
        .scrollEdgeEffectHidden(true, for: .all)
        .toolbarTitle("Server status")
        .topVariableBlur(color: Theme.colors.settingsBackground)
        .task {
            while !Task.isCancelled {
                connectionMonitor.refresh()
                await monitor.refresh()
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }

    private var summaryCard: some View {
        VStack(spacing: 0) {
            chartBlock

            Rectangle()
                .fill(Theme.colors.border)
                .frame(height: 1)

            summaryFooter
                .background(Theme.colors.settingsCard)
        }
        .background(Theme.colors.settingsCard)
        .clipShape(shape)
        .overlay(shape.strokeBorder(Theme.colors.sectionForeground, lineWidth: 1))
    }

    private var chartBlock: some View {
        Color.clear
            .aspectRatio(SettingsLayout.serverChartAspectRatio, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .overlay {
                ServerStatusChart(samples: monitor.samples)
                    .padding(.vertical, Theme.spacing.lg)
                    .padding(.trailing, Theme.spacing.lg)
                    .padding(.leading, Theme.spacing.lg - SettingsLayout.serverBarBleed)
            }
            .background {
                ZStack {
                    Theme.colors.settingsBackground
                    PhraseBackdropView(icon: "cellular.signal")
                }
            }
            .overlay {
                GeometryReader { proxy in
                    ServerStatusLeftBlur(color: Theme.colors.settingsBackground)
                        .frame(width: SettingsLayout.serverLeftBlurWidth, height: proxy.size.height)
                }
                .allowsHitTesting(false)
            }
    }

    private var summaryFooter: some View {
        HStack(alignment: .center, spacing: Theme.spacing.md) {
            VStack(alignment: .leading, spacing: Theme.spacing.xs) {
                Text("Bloom API")
                    .font(.system(
                        size: SettingsLayout.serverTitleFontSize,
                        weight: .bold,
                        design: .rounded
                    ))
                    .foregroundStyle(Theme.colors.text)
                Text(verbatim: monitor.address)
                    .font(.system(
                        size: SettingsLayout.serverAddressFontSize,
                        weight: .medium,
                        design: .rounded
                    ))
                    .foregroundStyle(Theme.colors.secondaryText)
            }

            Spacer(minLength: Theme.spacing.sm)

            VStack(alignment: .trailing, spacing: Theme.spacing.xs) {
                Text(verbatim: latestLatencyText)
                    .font(.system(
                        size: SettingsLayout.serverLatencyFontSize,
                        weight: .bold,
                        design: .rounded
                    ))
                    .foregroundStyle(Theme.colors.text)
                    .contentTransition(.numericText())
                    .animation(.smooth(duration: 0.3), value: latestLatencyText)
                Text("Latest ping")
                    .font(.system(
                        size: SettingsLayout.serverAddressFontSize,
                        weight: .medium,
                        design: .rounded
                    ))
                    .foregroundStyle(Theme.colors.secondaryText)
            }
        }
        .padding(.horizontal, Theme.spacing.lg)
        .padding(.vertical, Theme.spacing.lg)
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Theme.radius.xl, style: .continuous)
    }

    private var infoCard: some View {
        VStack(spacing: 0) {
            infoRow(title: "Status", value: statusValue)
            cardDivider
            infoRow(title: "Address", value: monitor.address)
            cardDivider
            infoRow(title: "Connection type", value: connectionType)
            cardDivider
            infoRow(title: "API version", value: monitor.apiVersion)
        }
        .background(
            Theme.colors.settingsCard,
            in: RoundedRectangle(cornerRadius: Theme.radius.xl, style: .continuous)
        )
    }

    private func infoRow(title: LocalizedStringKey, value: String) -> some View {
        HStack(spacing: Theme.spacing.md) {
            Text(title)
                .font(.system(size: SettingsLayout.serverInfoFontSize, weight: .medium, design: .rounded))
                .foregroundStyle(Theme.colors.text)

            Spacer(minLength: Theme.spacing.sm)

            Text(verbatim: value)
                .font(.system(size: SettingsLayout.serverInfoFontSize, weight: .regular, design: .rounded))
                .foregroundStyle(Theme.colors.secondaryText)
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, SettingsLayout.rowHorizontalInset)
        .frame(minHeight: SettingsLayout.keyRowHeight)
    }

    private var cardDivider: some View {
        Rectangle()
            .fill(Theme.colors.border)
            .frame(height: 1)
            .padding(.horizontal, SettingsLayout.rowHorizontalInset)
    }
}

#if DEBUG
    #Preview {
        NavigationStack {
            ServerStatusView(
                monitor: ServerStatusMonitor(
                    apiVersion: BloomManager.bloomRootVersion,
                    historyLimit: SettingsLayout.serverHistoryLimit
                )
            )
        }
        .environment(NetworkMonitor())
    }
#endif
