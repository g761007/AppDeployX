import Foundation
import Testing
@testable import Trident

/// AppState wired to the per-app model, on a throwaway store (no devices, no real settings).
@MainActor @Suite(.serialized)
struct AppStateWiringTests {
    let t = Date(timeIntervalSince1970: 1_000)

    func makeState() -> (AppState, SettingsStore) {
        let store = SettingsStore.temporary()
        let state = AppState(settings: store, loadSettings: false)
        state.roster.add(bundleID: "lumen", displayName: "Lumen", path: nil, now: t)
        state.roster.add(bundleID: "tidepool", displayName: "Tidepool", path: nil, now: t)
        state.records["lumen"] = AppBatchRecord(bundleID: "lumen", startedAt: t, results: [
            DeviceResult(deviceID: "A", deviceName: "Test A", outcome: .installed, buildNumber: "317", at: t)])
        return (state, store)
    }

    @Test func switchingAppsReplacesTheChecksAndForgetsManualOnes() {
        let (state, store) = makeState()
        defer { store.removeAll() }
        state.switchApp(to: "lumen")
        #expect(state.checkedDeviceIDs == ["A"])
        state.toggleChecked("X")
        state.switchApp(to: "tidepool")
        #expect(state.checkedDeviceIDs.isEmpty)          // never installed: nothing checked (S7)
        state.switchApp(to: "lumen")
        #expect(state.checkedDeviceIDs == ["A"])          // X was not kept (S2)
        #expect(store.defaults.string(forKey: AppState.currentAppKey) == "lumen")
    }

    @Test func anEmptyNumberBeepsExplainsAndDoesNotSwitch() {
        let (state, store) = makeState()
        defer { store.removeAll() }
        state.switchApp(to: "lumen")
        state.removeApp("tidepool")
        state.switchToSlot(2)
        #expect(state.currentBundleID == "lumen")
        #expect(state.transientStatus?.text == "⌘2 has no app (Tidepool was removed) · not switched, targets unchanged")
        #expect(state.checkedDeviceIDs == ["A"])
        state.switchToSlot(1)
        #expect(state.currentBundleID == "lumen")
    }

    @Test func aRemovedAppIsNotAddedBackByANewBuild() {
        let (state, store) = makeState()
        defer { store.removeAll() }
        state.removeApp("tidepool")
        state.recentBuilds = [BuildCandidate(appURL: URL(fileURLWithPath: "/dd/Tidepool.app"),
                                             info: AppBundleInfo(bundleIdentifier: "tidepool", displayName: "Tidepool"),
                                             buildDate: Date().addingTimeInterval(60), configuration: "Debug", projectName: "T"),
                              BuildCandidate(appURL: URL(fileURLWithPath: "/dd/Quill.app"),
                                             info: AppBundleInfo(bundleIdentifier: "quill", displayName: "Quill"),
                                             buildDate: Date().addingTimeInterval(60), configuration: "Debug", projectName: "Q")]
        state.addNewlyBuiltApps()
        #expect(state.roster.entries.map(\.id) == ["lumen", "quill"])
        #expect(state.roster.entry("quill")?.slot == 3)     // highest ever + 1
    }

    @Test func aFinishedBatchBecomesTheLastBatchAndTheOnDeviceHistory() {
        let (state, store) = makeState()
        defer { store.removeAll() }
        var app = AppBundleInfo(bundleIdentifier: "lumen", displayName: "Lumen")
        app.build = "318"
        let error = DeployError(kind: .unknown, title: "Failed", recovery: "", raw: "")
        let batch = BatchRun(appURL: URL(fileURLWithPath: "/dd/Lumen.app"), app: app, startedAt: t, jobs: [
            DeviceJob(device: Device(id: "B", name: "Test B", osVersion: "26"), state: .active(.succeeded(device: "Test B", at: t, launch: .notRequested))),
            DeviceJob(device: Device(id: "C", name: "Test C", osVersion: "26"), state: .active(.failed(error, at: t))),
            DeviceJob(device: Device(id: "D", name: "Test D", osVersion: "17"), state: .skipped(reason: "old iOS", canOverride: true)),
        ])
        state.recordResults(of: batch, bundleID: "lumen")
        #expect(state.records["lumen"]?.deviceIDs == ["B", "C"])          // skipped D is not part of it
        #expect(state.history["B"]?["lumen"]?.buildNumber == "318")
        #expect(state.history["C"] == nil)                                  // failed: nothing on the device

        // A retry with a newer build is merged into the record: mixed builds.
        app.build = "319"
        let retry = BatchRun(appURL: URL(fileURLWithPath: "/dd/Lumen.app"), app: app, startedAt: t, jobs: [
            DeviceJob(device: Device(id: "C", name: "Test C", osVersion: "26"), state: .active(.succeeded(device: "Test C", at: t, launch: .notRequested)))])
        state.batchMergesIntoRecord = true
        state.recordResults(of: retry, bundleID: "lumen")
        #expect(state.records["lumen"]?.deviceIDs == ["B", "C"])
        #expect(state.records["lumen"]?.installedBuilds.map(\.build) == ["318", "319"])
        #expect(AppBatchRecord.decodeAll(store.defaults.data(forKey: SettingsMigration.recordsKey))["lumen"]?.hasMixedBuilds == true)
    }
}

/// Fail → rebuild → retry onto the new build, through AppState's own record keeping (S5, spec
/// §3.5, §3.8). The engine does not run: the retried job's result is set by hand, nothing installs.
@MainActor @Suite(.serialized)
struct NewBuildRetryTests {
    func phone(_ id: String) -> Device {
        Device(id: id, name: "Test \(id)", osVersion: "18.5", connection: .usb, backend: .devicectl)
    }

    @Test func afterARetryOntoANewBuildThePageStillShowsTheWholeBatch() throws {
        let store = SettingsStore.temporary()
        defer { store.removeAll() }
        let state = AppState(settings: store, loadSettings: false)
        let t = Date(timeIntervalSince1970: 1_000)
        state.roster.add(bundleID: "lumen", displayName: "Lumen", path: nil, now: t)
        let a = phone("A"), b = phone("B"), d = phone("D")
        state.devices = [a, b, d]
        state.switchApp(to: "lumen")
        state.selection = TargetSelection(checked: [a.id, b.id, d.id], basis: .lastBatch(matchingGroupID: nil), isEdited: true)
        let url = URL(fileURLWithPath: "/tmp/Lumen.app")
        var v318 = AppBundleInfo(bundleIdentifier: "lumen", displayName: "Lumen"); v318.build = "318"
        var v319 = v318; v319.build = "319"

        // First batch on 318: A fails, B installs, D is stopped by the preflight check.
        let first = BatchRun(appURL: url, app: v318, startedAt: t, jobs: [
            DeviceJob(device: a, state: .active(.failed(ErrorTranslator.make(.deviceLocked, device: a, raw: ""), at: t))),
            DeviceJob(device: b, state: .active(.succeeded(device: b.name, at: t, launch: .notRequested))),
            DeviceJob(device: d, state: .skipped(reason: "Needs iOS 18.0", canOverride: true)),
        ])
        state.batchBundleID = "lumen"
        state.batch = first
        state.batchMergesIntoRecord = false
        state.recordResults(of: first, bundleID: "lumen")

        // Rebuilt as 319; Retry A. The new batch keeps B and D as they ended.
        let t2 = t.addingTimeInterval(600)
        var retried = BatchRun(appURL: url, app: v319, startedAt: t2, jobs: first.jobsForNewBuildRetry([a.id]))
        #expect(retried.jobs.map(\.id) == ["A", "B", "D"])
        #expect(retried[a.id]?.state == .queued)
        retried[a.id]?.state = .active(.succeeded(device: a.name, at: t2, launch: .notRequested))
        state.batch = retried
        state.batchMergesIntoRecord = true
        state.recordResults(of: retried, bundleID: "lumen")

        // Header counts the whole batch; B is still "Installed (318)"; mixed builds.
        let counts = try #require(state.batchCounts)
        #expect(UIText.batchCounts(counts) == "3 devices: 2 installed · 1 skipped")
        #expect(retried.buildNumber(for: try #require(retried[b.id])) == "318")
        #expect(retried.buildNumber(for: try #require(retried[a.id])) == "319")
        let record = try #require(state.records["lumen"])
        #expect(record.result(for: "A")?.buildNumber == "319")
        #expect(record.result(for: "B")?.buildNumber == "318")
        #expect(record.result(for: "B")?.at == t)             // B's result was not rewritten
        #expect(record.hasMixedBuilds)
        // D stays checked.
        #expect(state.checkedDeviceIDs.contains(d.id))
    }
}
