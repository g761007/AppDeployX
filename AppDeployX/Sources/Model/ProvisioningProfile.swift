//
//  ProvisioningProfile.swift
//  AppDeployX
//

import Foundation

/// The parts of an app's `embedded.mobileprovision` that preflight uses.
nonisolated struct ProvisioningProfile: Equatable, Sendable {
    var name: String?
    /// nil when the profile has no device list (App Store, enterprise).
    var provisionedDevices: Set<String>?
    var provisionsAllDevices = false
    var expirationDate: Date?

    /// Parses the decoded profile plist. `security cms -D` output may carry warning lines
    /// around the plist, so only the `<?xml … </plist>` part is read.
    static func parse(_ output: String) -> ProvisioningProfile? {
        guard let start = output.range(of: "<?xml"), let end = output.range(of: "</plist>", range: start.lowerBound..<output.endIndex),
              let plist = try? PropertyListSerialization.propertyList(from: Data(output[start.lowerBound..<end.upperBound].utf8), format: nil),
              let dict = plist as? [String: Any] else { return nil }
        var profile = ProvisioningProfile()
        profile.name = dict["Name"] as? String
        profile.provisionedDevices = (dict["ProvisionedDevices"] as? [String]).map { Set($0.map { $0.uppercased() }) }
        profile.provisionsAllDevices = dict["ProvisionsAllDevices"] as? Bool ?? false
        profile.expirationDate = dict["ExpirationDate"] as? Date
        return profile
    }

    /// Whether the profile lets the app run on this device; nil when it can't tell.
    func includes(deviceID: String) -> Bool? {
        if provisionsAllDevices { return true }
        guard let provisionedDevices else { return nil }
        return provisionedDevices.contains(deviceID.uppercased())
    }
}
