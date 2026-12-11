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
    var version: String? = nil
    var build: String? = nil
    /// `MinimumOSVersion`, e.g. "15.0".
    var minimumOSVersion: String? = nil
    /// `UIDeviceFamily`: 1 = iPhone, 2 = iPad. Empty when the key is missing.
    var deviceFamilies: Set<Int> = []
    /// When the build finished: the modification time of `_CodeSignature/CodeResources`.
    /// Info.plist's own time is not used: Xcode does not rewrite it when it did not change.
    var buildDate: Date? = nil

    /// "1.2 (34)", "1.2" or nil.
    var versionText: String? {
        switch (version, build) {
        case let (v?, b?) where v != b: return "\(v) (\(b))"
        case let (v?, _): return v
        case let (nil, b?): return "(\(b))"
        default: return nil
        }
    }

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
        var info = AppBundleInfo(bundleIdentifier: identifier, displayName: name)
        info.version = dict["CFBundleShortVersionString"] as? String
        info.build = dict["CFBundleVersion"] as? String
        info.minimumOSVersion = dict["MinimumOSVersion"] as? String
        info.deviceFamilies = Set((dict["UIDeviceFamily"] as? [Any] ?? []).compactMap { ($0 as? NSNumber)?.intValue })
        info.buildDate = buildDate(of: appURL)
        return info
    }

    /// Modification time of `_CodeSignature/CodeResources`, which code signing writes last.
    static func buildDate(of appURL: URL) -> Date? {
        let url = appURL.appendingPathComponent("_CodeSignature/CodeResources")
        return (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date
    }
}
