//
//  ConnectionTypeMonitor.swift
//  Bloom
//

import CoreTelephony
import Network
import Observation

/// Tracks whether the active path is cellular and the current radio technology.
@Observable
@MainActor
final class ConnectionTypeMonitor {
    private(set) var isCellular = false
    private(set) var radioTechnology: String?

    @ObservationIgnored private let pathMonitor = NWPathMonitor()
    @ObservationIgnored private let telephony = CTTelephonyNetworkInfo()

    init() {
        pathMonitor.pathUpdateHandler = { [weak self] path in
            let isCellular = path.status == .satisfied && path.usesInterfaceType(.cellular)
            MainActor.assumeIsolated {
                self?.isCellular = isCellular
            }
        }
        pathMonitor.start(queue: .main)
        refresh()
    }

    nonisolated deinit {
        pathMonitor.cancel()
    }

    func refresh() {
        let technologies = telephony.serviceCurrentRadioAccessTechnology
        let active = telephony.dataServiceIdentifier.flatMap { technologies?[$0] }
        radioTechnology = Self.label(for: active) ?? technologies?.values.compactMap(Self.label(for:)).first
    }

    private static func label(for technology: String?) -> String? {
        guard let technology else { return nil }
        switch technology {
        case CTRadioAccessTechnologyGPRS:
            return "GPRS"
        case CTRadioAccessTechnologyEdge:
            return "EDGE"
        case CTRadioAccessTechnologyWCDMA,
             CTRadioAccessTechnologyHSDPA,
             CTRadioAccessTechnologyHSUPA,
             CTRadioAccessTechnologyCDMAEVDORev0,
             CTRadioAccessTechnologyCDMAEVDORevA,
             CTRadioAccessTechnologyCDMAEVDORevB,
             CTRadioAccessTechnologyeHRPD:
            return "3G"
        case CTRadioAccessTechnologyCDMA1x:
            return "CDMA"
        case CTRadioAccessTechnologyLTE:
            return "LTE"
        case CTRadioAccessTechnologyNRNSA, CTRadioAccessTechnologyNR:
            return "5G"
        default:
            return nil
        }
    }
}
