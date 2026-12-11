//
//  AppBundleInfo.swift
//  AppDeployX
//

import Foundation

/// Reads an iOS .app's Info.plist (at the bundle root, not in Contents/).
/// `Bundle(url:)` is not used because it expects a macOS bundle layout.
nonisolated struct AppBundleInfo: Equatable, Sendable {
    let bundleIdentifier: String
    let displayName: String?

    static func read(appURL: URL) throws -> AppBundleInfo {
        let plistURL = appURL.appendingPathComponent("Info.plist")
        let data = try Data(contentsOf: plistURL)
        let plist = try PropertyListSerialization.propertyList(from: data, format: nil)
        guard let dict = plist as? [String: Any],
              let identifier = dict["CFBundleIdentifier"] as? String, !identifier.isEmpty else {
            throw CocoaError(.propertyListReadCorrupt, userInfo: [
                NSLocalizedDescriptionKey: "CFBundleIdentifier is missing in \(plistURL.path)"
            ])
        }
        let name = dict["CFBundleDisplayName"] as? String ?? dict["CFBundleName"] as? String
        return AppBundleInfo(bundleIdentifier: identifier, displayName: name)
    }
}
