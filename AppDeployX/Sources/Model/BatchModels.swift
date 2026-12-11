//
//  BatchModels.swift
//  AppDeployX
//

import Foundation

/// One device's part of a batch install.
nonisolated enum JobState: Equatable, Sendable {
    /// Waiting for a free install slot.
    case queued
    /// Not installed: the device is not ready, or a preflight check failed.
    /// `canOverride` is true for preflight problems ("Install Anyway").
    case skipped(reason: String, canOverride: Bool)
    /// Started; driven by the v1.1 install state machine.
    case active(InstallPhase)
}

nonisolated struct DeviceJob: Identifiable, Equatable, Sendable {
    /// Snapshot taken when the batch started; a refresh does not change a running batch.
    let device: Device
    var state: JobState
    /// True once the user cancelled this job; its end state is then always `.cancelled`.
    var didCancel = false

    var id: String { device.id }

    var isBusy: Bool {
        switch state {
        case .queued: return true
        case .skipped: return false
        case .active(let phase): return phase.isBusy
        }
    }

    var phase: InstallPhase? {
        if case .active(let phase) = state { return phase }
        return nil
    }
}

nonisolated struct BatchRun: Equatable, Sendable {
    let id: UUID
    let appURL: URL
    /// nil when the app's Info.plist could not be read (install still runs, launch can't).
    let app: AppBundleInfo?
    let startedAt: Date
    var jobs: [DeviceJob]

    init(id: UUID = UUID(), appURL: URL, app: AppBundleInfo?, startedAt: Date, jobs: [DeviceJob]) {
        self.id = id
        self.appURL = appURL
        self.app = app
        self.startedAt = startedAt
        self.jobs = jobs
    }

    var isBusy: Bool { jobs.contains { $0.isBusy } }
    var summary: BatchSummary { BatchSummary(jobs: jobs) }

    subscript(id: String) -> DeviceJob? {
        get { jobs.first { $0.id == id } }
        set {
            guard let newValue, let index = jobs.firstIndex(where: { $0.id == id }) else { return }
            jobs[index] = newValue
        }
    }
}

/// The same failure on several devices, shown once.
nonisolated struct MergedError: Equatable, Sendable {
    let error: DeployError
    var deviceNames: [String]
}

nonisolated struct BatchSummary: Equatable, Sendable {
    var succeeded = 0
    var failed = 0
    var skipped = 0
    var cancelled = 0
    var running = 0
    /// Failures grouped by kind and title, in device order.
    var mergedErrors: [MergedError] = []

    var total: Int { succeeded + failed + skipped + cancelled + running }

    init(jobs: [DeviceJob]) {
        for job in jobs {
            switch job.state {
            case .queued: running += 1
            case .skipped: skipped += 1
            case .active(let phase):
                switch phase {
                case .succeeded: succeeded += 1
                case .cancelled: cancelled += 1
                case .failed(let error, _):
                    failed += 1
                    if let i = mergedErrors.firstIndex(where: { $0.error.kind == error.kind && $0.error.title == error.title }) {
                        mergedErrors[i].deviceNames.append(job.device.name)
                    } else {
                        mergedErrors.append(MergedError(error: error, deviceNames: [job.device.name]))
                    }
                case .idle, .installing, .cancelling, .launching: running += 1
                }
            }
        }
    }
}
