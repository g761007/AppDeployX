import Foundation
import Testing
@testable import AppDeployX

struct DeviceGroupTests {
    func device(_ id: String) -> Device { Device(id: id, name: "Phone \(id)", osVersion: "18.5") }

    var groupX: DeviceGroup { DeviceGroup(name: "X testers", members: GroupRules.members(of: [device("A"), device("B")])) }
    var groupY: DeviceGroup { DeviceGroup(name: "Y testers", members: GroupRules.members(of: [device("C")])) }

    @Test func aBundleIDBelongsToTheLastGroupItWasUsedWith() {
        let x = groupX, y = groupY
        var groups = GroupRules.remember(bundleID: "com.x", groupID: x.id, in: [x, y])
        #expect(groups[0].bundleIDs == ["com.x"])
        groups = GroupRules.remember(bundleID: "com.x", groupID: y.id, in: groups)
        #expect(groups[0].bundleIDs.isEmpty)
        #expect(groups[1].bundleIDs == ["com.x"])
    }

    @Test func choosingAnAppChecksOnlyTheOnlineMembersOfItsGroup() throws {
        var x = groupX
        x.bundleIDs = ["com.x"]
        let result = try #require(GroupRules.autoCheck(bundleID: "com.x", groups: [x, groupY], lastTargets: [:],
                                                       listed: [device("A"), device("C")]))
        #expect(result.ids == ["A"])          // B is offline, C is not a member
        #expect(result.groupID == x.id)
    }

    @Test func withoutAGroupTheLastTargetsOfTheAppAreChecked() throws {
        let result = try #require(GroupRules.autoCheck(bundleID: "com.z", groups: [groupX], lastTargets: ["com.z": ["C", "gone"]],
                                                       listed: [device("A"), device("C")]))
        #expect(result.ids == ["C"])
        #expect(result.groupID == nil)
    }

    @Test func nothingIsAppliedWhenNoRememberedDeviceIsOnline() {
        var x = groupX
        x.bundleIDs = ["com.x"]
        #expect(GroupRules.autoCheck(bundleID: "com.x", groups: [x], lastTargets: [:], listed: [device("C")]) == nil)
        #expect(GroupRules.autoCheck(bundleID: "com.new", groups: [x], lastTargets: [:], listed: [device("A")]) == nil)
        // At launch the device list is still empty: keep the saved checks.
        #expect(GroupRules.autoCheck(bundleID: "com.x", groups: [x], lastTargets: [:], listed: []) == nil)
    }

    @Test func aBatchIsRememberedForTheAppliedGroupOnlyWhenItStayedInsideTheGroup() {
        let x = groupX
        #expect(GroupRules.groupToRemember(activeGroupID: x.id, groups: [x], installedIDs: ["A"]) == x.id)
        #expect(GroupRules.groupToRemember(activeGroupID: x.id, groups: [x], installedIDs: ["A", "B"]) == x.id)
        #expect(GroupRules.groupToRemember(activeGroupID: x.id, groups: [x], installedIDs: ["A", "C"]) == nil)
        #expect(GroupRules.groupToRemember(activeGroupID: nil, groups: [x], installedIDs: ["A"]) == nil)
        #expect(GroupRules.groupToRemember(activeGroupID: x.id, groups: [x], installedIDs: []) == nil)
    }

    @Test func checkingADeviceOutsideTheGroupLeavesTheGroup() {
        let x = groupX
        #expect(GroupRules.stillActive(groupID: x.id, groups: [x], checked: ["A"]) == x.id)
        #expect(GroupRules.stillActive(groupID: x.id, groups: [x], checked: ["A", "C"]) == nil)
        #expect(GroupRules.stillActive(groupID: x.id, groups: [], checked: ["A"]) == nil)   // deleted
    }

    @Test func offlineMembersKeepTheirLastSeenNames() {
        #expect(GroupRules.offlineMembers(of: groupX, listed: [device("A")]).map(\.name) == ["Phone B"])
    }

    @Test func groupsRoundTripThroughUserDefaultsData() throws {
        var x = groupX
        x.bundleIDs = ["com.x"]
        let y = groupY
        let data = try JSONEncoder().encode([x, y])
        #expect(GroupRules.decode(data) == [x, y])
        #expect(GroupRules.decode(nil).isEmpty)
    }
}
