//
//  Device.swift
//  AppDeployX
//

import Foundation

/// Which command-line tool talks to a device.
nonisolated enum BackendKind: String, Sendable, Equatable {
    case devicectl
    case iosDeploy = "ios-deploy"

    var displayName: String { rawValue }
}

/// How the Mac currently reaches a device.
nonisolated enum ConnectionType: Sendable, Equatable {
    case usb
    case wifi

    var displayName: String {
        switch self {
        case .usb: return "USB"
        case .wifi: return "Wi-Fi"
        }
    }
}

nonisolated struct Device: Identifiable, Hashable, Sendable {
    let id: String      // UDID
    let name: String
    let osVersion: String
    var connection: ConnectionType = .usb
    var backend: BackendKind = .iosDeploy
    /// False for a Wi-Fi device that devicectl can reach but has no open connection to yet.
    var isConnected: Bool = true
    var isPaired: Bool = true
    /// nil when unknown (ios-deploy devices).
    var developerModeEnabled: Bool? = nil
    /// Whether the backend reports it can install on this device now.
    var canInstall: Bool = true

    /// Major iOS version, or nil when it can't be parsed.
    var osMajorVersion: Int? {
        osVersion.split(separator: ".").first.flatMap { Int($0) }
    }
}
