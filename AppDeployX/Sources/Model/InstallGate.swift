//
//  InstallGate.swift
//  AppDeployX
//

import Foundation

/// Pure rules for when Install is allowed.
nonisolated enum InstallGate {
    /// Device problems known before installing, from the device list.
    static func deviceBlockReason(_ device: Device) -> String? {
        if device.backend == .iosDeploy && device.connection == .wifi {
            return "ios-deploy supports USB only. Connect \(device.name) with a cable, or remove the ForceBackend override."
        }
        if !device.isPaired {
            return "\(device.name) is not paired with this Mac. Unlock it, tap Trust, then refresh."
        }
        if device.developerModeEnabled == false {
            return "Developer Mode is off on \(device.name). Turn it on in Settings > Privacy & Security > Developer Mode, then refresh."
        }
        if !device.canInstall {
            return "\(device.name) can't accept installs right now. Unlock it and refresh, or install ios-deploy for older iOS versions."
        }
        return nil
    }

    /// Checked devices after a refresh: kept as they are (an unplugged device stays checked for
    /// when it comes back); when nothing is checked yet, the first listed device is checked.
    static func nextChecked(_ checked: Set<String>, devices: [Device]) -> Set<String> {
        if checked.isEmpty, let first = devices.first { return [first.id] }
        return checked
    }
}
