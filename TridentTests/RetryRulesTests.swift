import Foundation
import Testing
@testable import Trident

/// S5: the build is compared right before a retry.
struct RetryRulesTests {
    let t = Date(timeIntervalSince1970: 1_000)
    var b318: BuildIdentity { BuildIdentity(path: "/d/Lumen.app", buildDate: t, buildNumber: "318") }
    var b319: BuildIdentity { BuildIdentity(path: "/d/Lumen.app", buildDate: t.addingTimeInterval(60), buildNumber: "319") }

    @Test func sameBuildRetriesAsBefore() {
        #expect(RetryRules.plan(attempted: b318, onDisk: .ready(b318)) == .sameBuild)
    }

    @Test func aNewBuildIsNamedBeforeRetrying() {
        #expect(RetryRules.plan(attempted: b318, onDisk: .ready(b319)) == .newBuild(b319))
        var sameNumber = b318
        sameNumber.buildDate = t.addingTimeInterval(1)
        #expect(RetryRules.plan(attempted: b318, onDisk: .ready(sameNumber)) == .newBuild(sameNumber))
    }

    @Test func anUnreadableBuildIsNeverANewBuild() {
        #expect(RetryRules.plan(attempted: b318, onDisk: .unreadable) == .unreadable)
        #expect(RetryRules.plan(attempted: nil, onDisk: .unreadable) == .unreadable)
    }

    @Test func readingABuildStillBeingWrittenIsUnreadable() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("retry-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let app = dir.appendingPathComponent("Lumen.app")
        try FileManager.default.createDirectory(at: app.appendingPathComponent("_CodeSignature"), withIntermediateDirectories: true)
        let plist: [String: Any] = ["CFBundleIdentifier": "com.example.lumen", "CFBundleVersion": "319"]
        try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
            .write(to: app.appendingPathComponent("Info.plist"))
        try Data().write(to: app.appendingPathComponent("_CodeSignature/CodeResources"))

        #expect(RetryRules.read(appURL: app, now: Date()) == .unreadable)              // just written
        guard case .ready(let build) = RetryRules.read(appURL: app, now: Date().addingTimeInterval(10)) else {
            Issue.record("expected a readable build once it settled"); return
        }
        #expect(build.buildNumber == "319")
        #expect(RetryRules.read(appURL: dir.appendingPathComponent("Missing.app"), now: Date()) == .unreadable)
    }
}

/// Spec §3.8: one counting formula, every part adds up to the total.
struct TargetCountsTests {
    let t = Date(timeIntervalSince1970: 1_000)
    func device(_ id: String) -> Device { Device(id: id, name: id, osVersion: "18.5", backend: .devicectl) }
    func job(_ id: String, _ state: JobState) -> DeviceJob { DeviceJob(device: device(id), state: state) }
    let error = DeployError(kind: .unknown, title: "Failed", recovery: "", raw: "")

    @Test func idleCountsAddUpAndTheButtonNumberIsWillInstall() {
        let devices = [device("A"), device("B"), device("C")]
        let plan = BatchPlanner.plan(checked: ["A", "B", "offline"], devices: devices,
                                     appURL: URL(fileURLWithPath: "/x.app"), app: nil, isBusy: false)
        let c = TargetCounts.idle(checked: ["A", "B", "offline"], devices: devices, plan: plan)
        #expect(c == TargetCounts.Idle(connected: 3, checked: 3, willInstall: 2, skipped: 1))
        #expect(c.willInstall + c.skipped == c.checked)
    }

    @Test func batchCountsAddUpInEveryCombination() {
        let run = BatchRun(appURL: URL(fileURLWithPath: "/x.app"), app: nil, startedAt: t, jobs: [
            job("A", .active(.succeeded(device: "A", at: t, launch: .notRequested))),
            job("B", .active(.failed(error, at: t))),
            job("C", .skipped(reason: "r", canOverride: true)),
            job("D", .active(.installing(device: "D", startedAt: t))),
            job("E", .queued),
            job("F", .active(.cancelled(at: t))),
        ])
        let c = TargetCounts.batch(run, offline: 1)
        #expect(c.total == 7)
        #expect(c.sum == c.total)
        #expect([c.installed, c.failed, c.skipped, c.installing, c.waiting, c.cancelled] as [Int] == [1, 1, 2, 1, 1, 1])
        #expect(c.attempted == 5)
    }
}
