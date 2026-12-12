import Foundation
import Testing
@testable import Trident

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

    @Test func aBatchIsRememberedForTheAppliedGroupOnlyWhenItStayedInsideTheGroup() {
        let x = groupX
        #expect(GroupRules.groupToRemember(activeGroupID: x.id, groups: [x], installedIDs: ["A"]) == x.id)
        #expect(GroupRules.groupToRemember(activeGroupID: x.id, groups: [x], installedIDs: ["A", "B"]) == x.id)
        #expect(GroupRules.groupToRemember(activeGroupID: x.id, groups: [x], installedIDs: ["A", "C"]) == nil)
        #expect(GroupRules.groupToRemember(activeGroupID: nil, groups: [x], installedIDs: ["A"]) == nil)
        #expect(GroupRules.groupToRemember(activeGroupID: x.id, groups: [x], installedIDs: []) == nil)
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
