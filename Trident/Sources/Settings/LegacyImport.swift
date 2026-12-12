//
//  LegacyImport.swift
//  Trident
//

import Foundation

/// One-time import of AppDeployX 1.2 settings (bundle id `com.tw.AppDeployX`).
/// The old domain is only read, never changed, so AppDeployX 1.2 keeps working.
nonisolated enum LegacyImport {
    static let legacyDomain = "com.tw.AppDeployX"
    /// Set in the new domain once the import ran, with or without old settings.
    static let doneKey = "LegacyImportDone"

    /// Keys copied when the new domain has no value yet, each with the type it must have.
    /// Not copied: ForceBackend, LogDrawerExpanded, window frames and Sparkle's SU* keys.
    static let keys: [(name: String, isValid: (Any) -> Bool)] = [
        ("DeviceGroups", { ($0 as? Data).flatMap { try? JSONDecoder().decode([DeviceGroup].self, from: $0) } != nil }),
        ("LastTargetsByBundleID", { $0 is [String: [String]] }),
        ("CheckedDeviceIDs", { $0 is [String] }),
        ("BuildSearchFolders", { $0 is [String] }),
        ("LaunchAfterInstall", { $0 is Bool }),
        ("MaxConcurrentInstalls", { $0 is Int }),
        ("LastAppBundlePath", { $0 is String }),
        ("RecentAppBundlePaths", { $0 is [String] }),
        ("LastBatch", { $0 is Data }),
    ]

    nonisolated struct Report: Equatable, Sendable {
        var copied: [String] = []
        /// Present in both domains: the new value was kept.
        var keptExisting: [String] = []
        /// Present in the old domain with an unexpected type or unreadable data: not copied.
        var rejected: [String] = []
        /// Groups in the copied `DeviceGroups`.
        var groupCount = 0
    }

    /// The old app's settings, read without the search list (no global or argument domain).
    static func readLegacyDomain(named name: String = legacyDomain) -> [String: Any]? {
        UserDefaults.standard.persistentDomain(forName: name)
    }

    /// Copies the old settings into `defaults` once. Returns nil when the import already ran.
    static func run(legacy: [String: Any]?, into defaults: UserDefaults) -> Report? {
        guard !defaults.bool(forKey: doneKey) else { return nil }
        var report = Report()
        for (key, isValid) in keys {
            guard let value = legacy?[key] else { continue }
            if defaults.object(forKey: key) != nil {
                report.keptExisting.append(key)
            } else if !isValid(value) {
                report.rejected.append(key)
            } else {
                defaults.set(value, forKey: key)
                report.copied.append(key)
                if key == "DeviceGroups" { report.groupCount = GroupRules.decode(value as? Data).count }
            }
        }
        defaults.set(true, forKey: doneKey)
        return report
    }
}
