import Foundation
import Testing
@testable import Trident

/// S2, S3, S7: which devices are checked when an app is chosen.
struct TargetRulesTests {
    let t = Date(timeIntervalSince1970: 1_000)

    func record(_ bundleID: String, _ ids: [String], builds: [String?]? = nil, outcome: DeviceOutcome = .installed) -> AppBatchRecord {
        let builds = builds ?? ids.map { _ in "318" }
        return AppBatchRecord(bundleID: bundleID, startedAt: t, results: zip(ids, builds).map {
            DeviceResult(deviceID: $0, deviceName: "Test \($0)", outcome: outcome, buildNumber: $1, at: t)
        })
    }

    func group(_ name: String, _ ids: [String], apps: Set<String> = []) -> DeviceGroup {
        DeviceGroup(name: name, members: ids.map { .init(id: $0, name: "Test \($0)") }, bundleIDs: apps)
    }

    @Test func switchingAppsReplacesAllChecksWithThatAppsLastBatch() {
        let records = ["lumen": record("lumen", ["A", "B"]), "tidepool": record("tidepool", ["C"])]
        var onLumen = TargetRules.onSwitch(to: "lumen", records: records, groups: [])
        onLumen = TargetRules.toggle("X", in: onLumen)            // hand-checked on Lumen
        #expect(onLumen.checked == ["A", "B", "X"])
        let onTidepool = TargetRules.onSwitch(to: "tidepool", records: records, groups: [])
        #expect(onTidepool.checked == ["C"])                       // X is not carried over
        #expect(onTidepool.basis == .lastBatch(matchingGroupID: nil))
        #expect(!onTidepool.isEdited)
    }

    @Test func theLastBatchBeatsAGroupRememberedForTheApp() {
        let qa = group("QA", ["A", "B", "C"], apps: ["lumen"])
        let s = TargetRules.onSwitch(to: "lumen", records: ["lumen": record("lumen", ["A"])], groups: [qa])
        #expect(s.checked == ["A"])
        #expect(s.basis == .lastBatch(matchingGroupID: nil))
    }

    @Test func aLastBatchEqualToAGroupNamesTheGroup() {
        let qa = group("QA", ["A", "B"])
        let s = TargetRules.onSwitch(to: "lumen", records: ["lumen": record("lumen", ["B", "A"])], groups: [qa])
        #expect(s.basis == .lastBatch(matchingGroupID: qa.id))
    }

    @Test func withoutALastBatchTheRememberedGroupIsUsed() {
        let qa = group("QA", ["A", "B"], apps: ["lumen"])
        let s = TargetRules.onSwitch(to: "lumen", records: [:], groups: [qa])
        #expect(s.checked == ["A", "B"])
        #expect(s.basis == .group(qa.id))
    }

    /// S7 regression: 1.2.0 checked the first listed device automatically. 1.3 never does.
    @Test func anAppNeverInstalledStartsWithNothingChecked() {
        let s = TargetRules.onSwitch(to: "quill", records: ["lumen": record("lumen", ["A"])], groups: [group("QA", ["A"])])
        #expect(s.checked.isEmpty)
        #expect(s.basis == .none)
    }

    /// S3: an offline device of the last batch stays checked (it is skipped, not forgotten).
    @Test func offlineDevicesOfTheLastBatchStayChecked() {
        let s = TargetRules.onSwitch(to: "lumen", records: ["lumen": record("lumen", ["A", "offline"])], groups: [])
        #expect(s.checked == ["A", "offline"])
    }

    @Test func revertUndoesOnlyManualChanges() {
        let records = ["lumen": record("lumen", ["A", "B"])]
        var s = TargetRules.onSwitch(to: "lumen", records: records, groups: [])
        s = TargetRules.toggle("B", in: s)
        s = TargetRules.toggle("C", in: s)
        #expect(s.isEdited)
        let reverted = TargetRules.revert(s, bundleID: "lumen", records: records, groups: [])
        #expect(reverted.checked == ["A", "B"])
        #expect(!reverted.isEdited)

        let qa = group("QA", ["C", "D"])
        var fromGroup = TargetRules.toggle("D", in: TargetRules.apply(qa))
        fromGroup = TargetRules.revert(fromGroup, bundleID: "lumen", records: records, groups: [qa])
        #expect(fromGroup.checked == ["C", "D"])                  // back to the group, not the last batch
    }

    /// M9 (AF13): a group picked as it is can be reverted to the app's last batch.
    @Test func aPickedGroupRevertsToTheLastBatch() {
        let records = ["lumen": record("lumen", ["A", "B"])]
        let qa = group("QA", ["C", "D"])
        let reverted = TargetRules.revert(TargetRules.apply(qa), bundleID: "lumen", records: records, groups: [qa])
        #expect(reverted.checked == ["A", "B"])
        #expect(reverted.basis == .lastBatch(matchingGroupID: nil))
    }

    @Test func restoredChecksThatDifferFromTheLastBatchShowAsEdited() {
        let records = ["lumen": record("lumen", ["A"])]
        #expect(!TargetRules.restore(checked: ["A"], bundleID: "lumen", records: records, groups: []).isEdited)
        let edited = TargetRules.restore(checked: ["A", "B"], bundleID: "lumen", records: records, groups: [])
        #expect(edited.isEdited)
        #expect(edited.checked == ["A", "B"])
    }

    @Test func aGroupLastUsedForAnotherAppOffersThatAppButDoesNotSwitch() {
        let qa = group("QA", ["A"], apps: ["tidepool"])
        #expect(TargetRules.otherAppOfGroup(qa, currentBundleID: "lumen") == "tidepool")
        #expect(TargetRules.otherAppOfGroup(qa, currentBundleID: "tidepool") == nil)
        #expect(TargetRules.apply(qa).checked == ["A"])
    }

    @Test func retryResultsReplaceOnlyTheirDevicesAndMixedBuildsAreCounted() {
        var r = record("lumen", ["A", "B"], builds: ["318", "318"])
        r.results[1].outcome = .failed
        #expect(!r.hasMixedBuilds)
        r.merge([DeviceResult(deviceID: "B", deviceName: "Test B", outcome: .installed, buildNumber: "319", at: t)])
        #expect(r.deviceIDs == ["A", "B"])
        #expect(r.hasMixedBuilds)
        #expect(r.installedBuilds.map(\.build) == ["318", "319"])
        #expect(r.installedBuilds.map(\.count) == [1, 1])
    }

    @Test func recordsRoundTripThroughData() {
        let records = ["lumen": record("lumen", ["A"]), "tidepool": record("tidepool", ["B"], outcome: .imported)]
        #expect(AppBatchRecord.decodeAll(AppBatchRecord.encodeAll(records)) == records)
        #expect(AppBatchRecord.decodeAll(nil).isEmpty)
    }
}
