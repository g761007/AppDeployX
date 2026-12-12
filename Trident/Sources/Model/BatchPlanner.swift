//
//  BatchPlanner.swift
//  Trident
//

import Foundation

nonisolated struct BatchPlan: Equatable, Sendable {
    /// One job per checked, listed device, in list order: `.queued` or `.skipped`.
    var jobs: [DeviceJob]
    /// Why Install is disabled, or nil when at least one device will install.
    var disabledReason: String?

    var queuedCount: Int { jobs.filter { $0.state == .queued }.count }
}

/// Decides which checked devices a batch installs to and which it skips. Pure, unit tested.
nonisolated enum BatchPlanner {
    /// - Parameters:
    ///   - checked: checked device IDs (may include devices that are not listed now).
    ///   - app: the app's Info.plist values, or nil when unreadable (preflight is then skipped).
    ///   - overrides: devices whose preflight problem the user chose to ignore ("Install Anyway").
    ///   - profile: the app's embedded provisioning profile, or nil (profile checks are then skipped).
    static func plan(checked: Set<String>, devices: [Device], appURL: URL?, app: AppBundleInfo?,
                     profile: ProvisioningProfile? = nil, overrides: Set<String> = [], isBusy: Bool,
                     now: Date = Date()) -> BatchPlan {
        let targets = devices.filter { checked.contains($0.id) }
        let jobs = targets.map { device -> DeviceJob in
            if let reason = InstallGate.deviceBlockReason(device) {
                return DeviceJob(device: device, state: .skipped(reason: reason, canOverride: false))
            }
            if let app, !overrides.contains(device.id), let problem = Preflight.problem(device: device, app: app, profile: profile, now: now) {
                return DeviceJob(device: device, state: .skipped(reason: problem, canOverride: true))
            }
            return DeviceJob(device: device, state: .queued)
        }

        let reason: String?
        if isBusy {
            reason = String(localized: "An install is in progress.")
        } else if targets.isEmpty {
            reason = String(localized: "Check at least one device.")
        } else if appURL == nil {
            reason = String(localized: "Choose an .app first.")
        } else if !jobs.contains(where: { $0.state == .queued }) {
            if jobs.count == 1, case .skipped(let only, _) = jobs[0].state {
                reason = only
            } else {
                reason = String(localized: "None of the checked devices can install now. See the note under each device.")
            }
        } else {
            reason = nil
        }
        return BatchPlan(jobs: jobs, disabledReason: reason)
    }
}
