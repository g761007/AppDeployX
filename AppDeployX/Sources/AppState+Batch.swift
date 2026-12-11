//
//  AppState+Batch.swift
//  AppDeployX
//

import Foundation

extension AppState {
    /// Hidden setting: `defaults write com.tw.AppDeployX MaxConcurrentInstalls <n>`.
    var maxConcurrentInstalls: Int {
        let value = UserDefaults.standard.integer(forKey: "MaxConcurrentInstalls")
        return value > 0 ? value : BatchEngine.defaultMaxConcurrent
    }

    func toggleChecked(_ device: Device) {
        if checkedDeviceIDs.contains(device.id) {
            checkedDeviceIDs.remove(device.id)
        } else {
            checkedDeviceIDs.insert(device.id)
        }
    }

    /// Installs the chosen app to every checked device that is ready.
    func installBatch() {
        let plan = plan
        guard let appURL, plan.disabledReason == nil else {
            if let reason = plan.disabledReason { appendLog(reason) }
            return
        }
        appendLog("=== Batch install: \(plan.queuedCount) of \(plan.jobs.count) device(s), up to \(maxConcurrentInstalls) at once ===")
        appendLog("App: \(appURL.path)")
        for job in plan.jobs {
            if case .skipped(let reason, _) = job.state {
                appendLog("Skipped: \(reason)", device: job.device)
            }
        }
        engine.start(appURL: appURL, app: appInfo, jobs: plan.jobs,
                     launchAfterInstall: launchAfterInstall, maxConcurrent: maxConcurrentInstalls)
    }

    func cancelInstall(deviceID: String) {
        guard let job = batch?[deviceID] else { return }
        appendLog("Cancel requested", device: job.device)
        engine.cancel(id: deviceID)
    }

    func cancelAll() {
        guard isInstalling else { return }
        appendLog("=== Cancel all requested ===")
        engine.cancelAll()
    }

    func batchFinished(_ batch: BatchRun) {
        let s = batch.summary
        appendLog("=== Batch finished: \(s.succeeded) installed, \(s.failed) failed, \(s.skipped) skipped, \(s.cancelled) cancelled ===")
    }
}
