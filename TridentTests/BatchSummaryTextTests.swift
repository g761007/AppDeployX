import Foundation
import Testing
@testable import Trident

struct BatchSummaryTextTests {
    let t0 = Date(timeIntervalSince1970: 1_000)
    let locked = DeployError(kind: .deviceLocked, title: "Device is locked", recovery: "Unlock it and try again.", raw: "raw")

    func job(_ id: String, backend: BackendKind = .devicectl, _ state: JobState) -> DeviceJob {
        DeviceJob(device: Device(id: "UDID-\(id)", name: "Phone \(id)", osVersion: "18.5", backend: backend), state: state)
    }

    func batch(_ jobs: [DeviceJob]) -> BatchRun {
        var app = AppBundleInfo(bundleIdentifier: "com.example.demo", displayName: "Demo")
        app.version = "1.2"; app.build = "34"
        return BatchRun(appURL: URL(fileURLWithPath: "/tmp/Demo.app"), app: app, startedAt: t0, jobs: jobs)
    }

    var finished: BatchRun {
        batch([
            job("A", .active(.succeeded(device: "Phone A", at: t0.addingTimeInterval(5), launch: .notRequested))),
            job("B", .active(.failed(locked, at: t0.addingTimeInterval(12)))),
            job("C", .skipped(reason: "Needs iOS 19.0; Phone C has iOS 18.5.", canOverride: true)),
            job("D", backend: .iosDeploy, .active(.succeeded(device: "Phone D", at: t0.addingTimeInterval(8), launch: .notRequested))),
            job("E", .active(.cancelled(at: t0.addingTimeInterval(3)))),
        ])
    }

    @Test func headlineCountsAttemptedDevicesAndUsesTheLastEndTime() {
        #expect(finished.headline(now: t0.addingTimeInterval(999)) == "2/4 installed, 1 failed, 1 cancelled, 1 skipped · 0:12")
    }

    @Test func runningHeadlineUsesTheCurrentTime() {
        let running = batch([job("A", .queued), job("B", .active(.succeeded(device: "Phone B", at: t0, launch: .notRequested)))])
        #expect(running.finishedAt == nil)
        #expect(running.headline(now: t0.addingTimeInterval(75)) == "1/2 installed, 1 running · 1:15")
    }

    @Test func retryFailedPicksOnlyFailedDevices() {
        #expect(finished.failedIDs == ["UDID-B"])
    }

    @Test func launchAllPicksInstalledDevicectlDevicesOnly() {
        // D was installed with ios-deploy, which can't launch.
        #expect(finished.launchableIDs == ["UDID-A"])
    }

    @Test func summaryTextHasEveryDeviceButNoIdentifiers() {
        let text = finished.summaryText(now: t0)
        #expect(text == """
        Trident: Demo 1.2 (34)
        2/4 installed, 1 failed, 1 cancelled, 1 skipped · 0:12
        ✓ Phone A: Installed
        ✗ Phone B: Device is locked. Unlock it and try again.
        – Phone C: Skipped. Needs iOS 19.0; Phone C has iOS 18.5.
        ✓ Phone D: Installed
        – Phone E: Cancelled
        """)
        #expect(!text.contains("UDID"))
        #expect(!text.contains("raw"))
    }

    @Test func notificationNamesFailuresOnceAndBadgeCountsThem() {
        let text = finished.notificationText()
        #expect(text.title == "Demo 1.2 (34): 2/5 installed · 1 failed · 1 skipped · 1 cancelled")
        #expect(text.body == "Device is locked: Phone B")
        #expect(finished.dockBadge == "1")
        // A checked device that was not connected counts as skipped, like the table header.
        #expect(finished.notificationText(offline: 1).title == "Demo 1.2 (34): 2/6 installed · 1 failed · 2 skipped · 1 cancelled")

        let ok = batch([job("A", .active(.succeeded(device: "Phone A", at: t0.addingTimeInterval(3), launch: .notRequested)))])
        #expect(ok.notificationText().title == "Demo 1.2 (34): 1/1 installed")
        #expect(ok.notificationText().body == "")
        #expect(ok.dockBadge == nil)
    }
}
