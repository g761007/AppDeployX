//
//  InstallGate.swift
//  AppDeployX
//

import Foundation

/// Pure rules for when Install is allowed.
nonisolated enum InstallGate {
    /// Why Install is disabled, or nil when it can run.
    static func blockReason(device: Device?, appURL: URL?, isBusy: Bool) -> String? {
        if isBusy { return "An install is in progress." }
        if device == nil { return "Select a device first." }
        if appURL == nil { return "Choose an .app first." }
        return nil
    }

    /// Keeps the previous selection when that device is still listed, otherwise picks the first one.
    static func nextSelection(previousID: String?, devices: [Device]) -> String? {
        if let previousID, devices.contains(where: { $0.id == previousID }) { return previousID }
        return devices.first?.id
    }
}
