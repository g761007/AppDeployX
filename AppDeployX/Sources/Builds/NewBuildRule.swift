//
//  NewBuildRule.swift
//  AppDeployX
//

import Foundation

/// When to show "New build detected". Pure, unit tested.
nonisolated enum NewBuildRule {
    /// Identifies one build, so "Ignore" hides it until the app is built again.
    static func key(_ build: BuildCandidate) -> String {
        "\(build.appURL.standardizedFileURL.path)|\(build.buildDate.timeIntervalSince1970)"
    }

    /// The newest build of the chosen app (same bundle id) that is newer than the chosen one
    /// and not ignored. Builds of other apps never show the banner.
    static func banner(builds: [BuildCandidate], selected: AppBundleInfo?, ignored: Set<String>) -> BuildCandidate? {
        guard let selected else { return nil }
        let selectedDate = selected.buildDate ?? .distantPast
        return builds
            .filter { $0.info.bundleIdentifier == selected.bundleIdentifier && $0.buildDate > selectedDate && !ignored.contains(key($0)) }
            .max { $0.buildDate < $1.buildDate }
    }
}
