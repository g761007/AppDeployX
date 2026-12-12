//
//  BackendSelector.swift
//  Trident
//

import Foundation

/// Decides which backend serves each device. Pure, unit tested.
nonisolated enum BackendSelector {
    /// devicectl is used for iOS 17 and later. Earlier versions go to ios-deploy when it sees
    /// the device (community guidance; Apple documents no minimum iOS version for devicectl).
    static let devicectlMinimumMajorVersion = 17

    /// - Parameters:
    ///   - devicectl: devicectl's devices, or nil when devicectl is not available.
    ///   - iosDeploy: ios-deploy's (USB) devices, or nil when ios-deploy is not installed.
    ///   - force: the hidden `ForceBackend` override.
    /// The result lists USB devices first, then connected Wi-Fi, then on-demand Wi-Fi devices,
    /// so the default selection is the most reliable device.
    static func merge(devicectl: [Device]?, iosDeploy: [Device]?, force: BackendKind?) -> [Device] {
        sortedForDisplay(choose(devicectl: devicectl, iosDeploy: iosDeploy, force: force))
    }

    static func sortedForDisplay(_ devices: [Device]) -> [Device] {
        func rank(_ d: Device) -> Int { d.connection == .usb ? 0 : (d.isConnected ? 1 : 2) }
        return devices.enumerated()
            .sorted { (rank($0.element), $0.offset) < (rank($1.element), $1.offset) }
            .map(\.element)
    }

    private static func choose(devicectl: [Device]?, iosDeploy: [Device]?, force: BackendKind?) -> [Device] {
        let fallback = iosDeploy ?? []

        switch force {
        case .devicectl:
            return devicectl ?? []
        case .iosDeploy:
            // ios-deploy is USB only: still show Wi-Fi devices so the user sees why they are blocked.
            let wifiOnly = (devicectl ?? []).filter { d in
                d.connection == .wifi && !fallback.contains { $0.id == d.id }
            }.map { d -> Device in
                var copy = d
                copy.backend = .iosDeploy
                return copy
            }
            return fallback + wifiOnly
        case nil:
            break
        }

        guard let devicectl else { return fallback }

        var merged: [Device] = devicectl.map { device in
            let isOld = device.osMajorVersion.map { $0 < devicectlMinimumMajorVersion } ?? false
            if (!device.canInstall || isOld), let usb = fallback.first(where: { $0.id == device.id }) {
                return usb
            }
            return device
        }
        merged += fallback.filter { usb in !merged.contains { $0.id == usb.id } }
        return merged
    }

    /// Reads the `ForceBackend` user default (`defaults write io.github.g761007.trident-ios ForceBackend ios-deploy`).
    static func forcedBackend(_ value: String?) -> BackendKind? {
        value.flatMap { BackendKind(rawValue: $0.trimmingCharacters(in: .whitespaces).lowercased()) }
    }
}
