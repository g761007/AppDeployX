//
//  AppState+Batch.swift
//  Trident
//

import Foundation
import AppKit
import UserNotifications

extension AppState {
    /// Hidden setting: `defaults write io.github.g761007.trident-ios MaxConcurrentInstalls <n>`.
    var maxConcurrentInstalls: Int {
        let value = UserDefaults.standard.integer(forKey: "MaxConcurrentInstalls")
        return value > 0 ? value : BatchEngine.defaultMaxConcurrent
    }

    /// Reads the chosen app's provisioning profile in the background for the preflight check.
    func loadProfile() {
        appProfile = nil
        guard let url = appURL else { return }
        Task {
            let profile = await ProfileReader.read(appURL: url)
            guard appURL == url else { return }   // another app was chosen meanwhile
            appProfile = profile
            if profile == nil {
                appendLog("No readable embedded.mobileprovision; the provisioning profile check is skipped.")
            }
        }
    }

    /// The preflight problem shown under a device for the chosen app, if any.
    func preflightProblem(for device: Device) -> String? {
        guard let app = appInfo else { return nil }
        return Preflight.problem(device: device, app: app, profile: appProfile)
    }

    func toggleChecked(_ device: Device) {
        if checkedDeviceIDs.contains(device.id) {
            checkedDeviceIDs.remove(device.id)
        } else {
            checkedDeviceIDs.insert(device.id)
        }
        activeGroupID = GroupRules.stillActive(groupID: activeGroupID, groups: groups, checked: checkedDeviceIDs)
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
        let targets = plan.jobs.filter { $0.state == .queued }.map(\.id)
        lastBatch = LastBatch(appPath: appURL.path, deviceIDs: targets)
        rememberTargets(targets)
        engine.start(appURL: appURL, app: appInfo, jobs: plan.jobs,
                     launchAfterInstall: launchAfterInstall, maxConcurrent: maxConcurrentInstalls)
    }

    var installAgainUnavailableReason: String? {
        guard let lastBatch else { return "No batch has run yet." }
        return lastBatch.unavailableReason(appExists: FileManager.default.fileExists(atPath: lastBatch.appPath),
                                           listedDeviceIDs: Set(devices.map(\.id)), isBusy: isInstalling)
    }

    /// Installs the last batch's app (usually rebuilt since) to the last batch's devices.
    func installAgain() {
        guard let lastBatch else { return }
        if let reason = installAgainUnavailableReason {
            appendLog(reason)
            return
        }
        if appURL?.path != lastBatch.appPath {
            selectApp(lastBatch.appURL, source: "install again")
        } else {
            // Re-read Info.plist: the app was probably rebuilt.
            appURL = lastBatch.appURL
        }
        checkedDeviceIDs = Set(lastBatch.deviceIDs)
        installBatch()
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

    /// Installs again to some devices of the last batch (a failed row, or "Retry Failed").
    func retry(_ ids: [String]) {
        guard !ids.isEmpty, let batch, !batch.isBusy else { return }
        appendLog("=== Retry: \(ids.count) device(s) ===")
        engine.rerun(ids: ids, launchAfterInstall: launchAfterInstall, maxConcurrent: maxConcurrentInstalls)
    }

    func retryFailed() {
        retry(batch?.failedIDs ?? [])
    }

    /// Installs to a device that preflight skipped, ignoring the check from now on for this app.
    func installAnyway(_ deviceID: String) {
        preflightOverrides.insert(deviceID)
        retry([deviceID])
    }

    func launchAll() {
        guard let ids = batch?.launchableIDs, !ids.isEmpty else { return }
        appendLog("=== Launch on \(ids.count) device(s) ===")
        engine.launch(ids: ids)
    }

    func copySummary() {
        guard let batch else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(batch.summaryText(now: Date()), forType: .string)
    }

    func batchFinished(_ batch: BatchRun) {
        let s = batch.summary
        appendLog("=== Batch finished: \(s.succeeded) installed, \(s.failed) failed, \(s.skipped) skipped, \(s.cancelled) cancelled ===")
        // Only when the user is in another app; the window shows the result otherwise.
        guard !NSApp.isActive else { return }
        NSApp.dockTile.badgeLabel = batch.dockBadge
        let (title, body) = batch.notificationText
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            center.add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
        }
    }
}
