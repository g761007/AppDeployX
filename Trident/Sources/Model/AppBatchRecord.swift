//
//  AppBatchRecord.swift
//  Trident
//

import Foundation

/// How one device ended in an app's last batch.
nonisolated enum DeviceOutcome: String, Codable, Sendable {
    case installed
    case failed
    case cancelled
    /// Imported from AppDeployX 1.2, which kept the targets but not the results.
    case imported
}

nonisolated struct DeviceResult: Codable, Equatable, Sendable {
    var deviceID: String
    /// Last seen name, shown while the device is not connected. Never the UDID.
    var deviceName: String
    var outcome: DeviceOutcome
    /// `CFBundleVersion` that was installed (or attempted).
    var buildNumber: String?
    var at: Date?
}

/// An app's last batch: the devices an install was tried on (skipped devices are not part of it),
/// with each device's result. One record per bundle id; it decides the checks when the app is chosen.
nonisolated struct AppBatchRecord: Codable, Equatable, Sendable {
    var bundleID: String
    var startedAt: Date
    var results: [DeviceResult]

    var deviceIDs: [String] { results.map(\.deviceID) }

    func result(for deviceID: String) -> DeviceResult? {
        results.first { $0.deviceID == deviceID }
    }

    /// Installed build numbers and how many devices have each, oldest number first;
    /// more than one entry means "Mixed builds: 318 ×1 · 319 ×1".
    var installedBuilds: [(build: String, count: Int)] {
        var counts: [String: Int] = [:]
        for r in results where r.outcome == .installed { if let b = r.buildNumber { counts[b, default: 0] += 1 } }
        return counts.sorted { Preflight.compareVersions($0.key, $1.key) == .orderedAscending }.map { ($0.key, $0.value) }
    }

    var hasMixedBuilds: Bool { installedBuilds.count > 1 }

    /// Puts a retry's results in place of the earlier ones for the same devices; other devices
    /// keep theirs, so a retry with a new build makes the record mixed.
    mutating func merge(_ newer: [DeviceResult]) {
        for r in newer {
            if let i = results.firstIndex(where: { $0.deviceID == r.deviceID }) { results[i] = r } else { results.append(r) }
        }
    }

    static func decodeAll(_ data: Data?) -> [String: AppBatchRecord] {
        data.flatMap { try? JSONDecoder().decode([String: AppBatchRecord].self, from: $0) } ?? [:]
    }

    static func encodeAll(_ records: [String: AppBatchRecord]) -> Data? {
        try? JSONEncoder().encode(records)
    }
}
