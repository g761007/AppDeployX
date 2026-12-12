import Foundation
import Testing
@testable import Trident

/// S6: "Install Anyway" holds for one device × app × build and resumes the check on a new build.
struct OverrideRulesTests {
    let t = Date(timeIntervalSince1970: 1_000)
    var b318: BuildIdentity { BuildIdentity(path: "/d/Lumen.app", buildDate: t, buildNumber: "318") }
    var b319: BuildIdentity { BuildIdentity(path: "/d/Lumen.app", buildDate: t.addingTimeInterval(60), buildNumber: "319") }

    @Test func activeForTheBuildItWasGivenFor() {
        let o = OverrideRules.adding(deviceID: "D", bundleID: "lumen", build: b318, to: [])
        #expect(OverrideRules.status(deviceID: "D", bundleID: "lumen", current: b318, overrides: o) == .active)
        #expect(OverrideRules.activeDeviceIDs(bundleID: "lumen", current: b318, overrides: o) == ["D"])
    }

    @Test func aNewBuildResumesTheCheck() {
        let o = OverrideRules.adding(deviceID: "D", bundleID: "lumen", build: b318, to: [])
        #expect(OverrideRules.status(deviceID: "D", bundleID: "lumen", current: b319, overrides: o) == .resumed(oldBuild: b318))
        #expect(OverrideRules.activeDeviceIDs(bundleID: "lumen", current: b319, overrides: o).isEmpty)
    }

    @Test func aRebuildWithTheSameNumberAlsoResumes() {
        let o = OverrideRules.adding(deviceID: "D", bundleID: "lumen", build: b318, to: [])
        var rebuilt = b318
        rebuilt.buildDate = t.addingTimeInterval(5)
        #expect(OverrideRules.status(deviceID: "D", bundleID: "lumen", current: rebuilt, overrides: o) == .resumed(oldBuild: b318))
    }

    @Test func onlyThatDeviceAndThatApp() {
        let o = OverrideRules.adding(deviceID: "D", bundleID: "lumen", build: b318, to: [])
        #expect(OverrideRules.status(deviceID: "C", bundleID: "lumen", current: b318, overrides: o) == .none)
        #expect(OverrideRules.status(deviceID: "D", bundleID: "tidepool", current: b318, overrides: o) == .none)
        #expect(OverrideRules.activeDeviceIDs(bundleID: "tidepool", current: b318, overrides: o).isEmpty)
    }

    /// Switching apps does not clear it: the set is not keyed by the current app.
    @Test func survivesSwitchingToAnotherAppAndBack() {
        var o = OverrideRules.adding(deviceID: "D", bundleID: "lumen", build: b318, to: [])
        o = OverrideRules.adding(deviceID: "D", bundleID: "tidepool", build: b319, to: o)
        #expect(OverrideRules.status(deviceID: "D", bundleID: "lumen", current: b318, overrides: o) == .active)
        #expect(OverrideRules.status(deviceID: "D", bundleID: "tidepool", current: b319, overrides: o) == .active)
    }

    @Test func tickingAgainForTheNewBuildReplacesTheOldOne() {
        var o = OverrideRules.adding(deviceID: "D", bundleID: "lumen", build: b318, to: [])
        o = OverrideRules.adding(deviceID: "D", bundleID: "lumen", build: b319, to: o)
        #expect(o.count == 1)
        #expect(OverrideRules.status(deviceID: "D", bundleID: "lumen", current: b319, overrides: o) == .active)
        #expect(OverrideRules.removing(deviceID: "D", bundleID: "lumen", from: o).isEmpty)
    }

    @Test func theResumedNoteStaysUntilTheNextInstallOfThatDevice() {
        let o = OverrideRules.adding(deviceID: "D", bundleID: "lumen", build: b318, to: [])
        let otherInstalled = OverrideRules.afterInstall(deviceIDs: ["C"], bundleID: "lumen", current: b319, overrides: o)
        #expect(OverrideRules.status(deviceID: "D", bundleID: "lumen", current: b319, overrides: otherInstalled) == .resumed(oldBuild: b318))
        let installed = OverrideRules.afterInstall(deviceIDs: ["D"], bundleID: "lumen", current: b319, overrides: o)
        #expect(OverrideRules.status(deviceID: "D", bundleID: "lumen", current: b319, overrides: installed) == .none)
        let stillActive = OverrideRules.afterInstall(deviceIDs: ["D"], bundleID: "lumen", current: b318, overrides: o)
        #expect(OverrideRules.status(deviceID: "D", bundleID: "lumen", current: b318, overrides: stillActive) == .active)
    }
}
