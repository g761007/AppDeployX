//
//  InstallGate.swift
//  Trident
//

import Foundation

/// Pure rules for when Install is allowed.
nonisolated enum InstallGate {
    /// Device problems known before installing, from the device list.
    static func deviceBlockReason(_ device: Device) -> String? {
        if device.backend == .iosDeploy && device.connection == .wifi {
            return String(localized: "ios-deploy supports USB only. Connect \(device.name) with a cable, or remove the ForceBackend override.")
        }
        if !device.isPaired {
            return String(localized: "\(device.name) is not paired with this Mac. Unlock it, tap Trust, then refresh.")
        }
        if device.developerModeEnabled == false {
            return String(localized: "Developer Mode is off on \(device.name). Turn it on in Settings > Privacy & Security > Developer Mode, then refresh.")
        }
        if !device.canInstall {
            return String(localized: "\(device.name) can't accept installs right now. Unlock it and refresh, or install ios-deploy for older iOS versions.")
        }
        return nil
    }
}
