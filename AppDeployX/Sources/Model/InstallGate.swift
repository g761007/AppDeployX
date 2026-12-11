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
}
