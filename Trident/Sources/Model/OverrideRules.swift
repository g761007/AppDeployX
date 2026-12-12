//
//  OverrideRules.swift
//  Trident
//

import Foundation

/// "Install Anyway" for one device × one app × one build (spec §3.4, S6).
/// Kept in memory only: after a relaunch every check runs again (fails safe).
nonisolated struct InstallOverride: Hashable, Sendable {
    var deviceID: String
    var bundleID: String
    var build: BuildIdentity
}

nonisolated enum OverrideStatus: Equatable, Sendable {
    case none
    /// The preflight check is skipped for the current build.
    case active
    /// The override was for an older build; the check runs again ("Check resumed (build changed)").
    case resumed(oldBuild: BuildIdentity)
}

/// Pure, unit tested.
nonisolated enum OverrideRules {
    static func status(deviceID: String, bundleID: String, current: BuildIdentity?,
                       overrides: Set<InstallOverride>) -> OverrideStatus {
        let mine = overrides.filter { $0.deviceID == deviceID && $0.bundleID == bundleID }
        guard !mine.isEmpty else { return .none }
        if let current, mine.contains(where: { $0.build == current }) { return .active }
        // Several stale builds: report the newest one.
        let old = mine.map(\.build).max { ($0.buildDate ?? .distantPast) < ($1.buildDate ?? .distantPast) }!
        return .resumed(oldBuild: old)
    }

    /// Devices whose preflight problem is skipped for this app and build (for `BatchPlanner`).
    static func activeDeviceIDs(bundleID: String, current: BuildIdentity?, overrides: Set<InstallOverride>) -> Set<String> {
        guard let current else { return [] }
        return Set(overrides.filter { $0.bundleID == bundleID && $0.build == current }.map(\.deviceID))
    }

    /// The user ticked "Install Anyway": replaces any older override of the same device and app.
    static func adding(deviceID: String, bundleID: String, build: BuildIdentity,
                       to overrides: Set<InstallOverride>) -> Set<InstallOverride> {
        var result = overrides.filter { !($0.deviceID == deviceID && $0.bundleID == bundleID) }
        result.insert(InstallOverride(deviceID: deviceID, bundleID: bundleID, build: build))
        return result
    }

    /// The user unticked it.
    static func removing(deviceID: String, bundleID: String, from overrides: Set<InstallOverride>) -> Set<InstallOverride> {
        overrides.filter { !($0.deviceID == deviceID && $0.bundleID == bundleID) }
    }

    /// After an install: a resumed (stale) override has done its job and is dropped; an active one stays.
    static func afterInstall(deviceIDs: Set<String>, bundleID: String, current: BuildIdentity?,
                             overrides: Set<InstallOverride>) -> Set<InstallOverride> {
        overrides.filter { o in
            !(deviceIDs.contains(o.deviceID) && o.bundleID == bundleID && o.build != current)
        }
    }
}
