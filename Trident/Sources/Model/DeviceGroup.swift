//
//  DeviceGroup.swift
//  Trident
//

import Foundation

/// A named set of devices, e.g. "Test phones for app X". Stored in UserDefaults on this Mac only.
nonisolated struct DeviceGroup: Codable, Identifiable, Equatable, Sendable {
    nonisolated struct Member: Codable, Equatable, Sendable {
        var id: String      // UDID
        var name: String    // last seen name, shown while the device is offline
    }

    var id = UUID()
    var name: String
    var members: [Member]
    /// Apps this group was last used for. A bundle id belongs to one group at most.
    var bundleIDs: Set<String> = []

    var memberIDs: Set<String> { Set(members.map(\.id)) }
}

/// Group rules. Pure, unit tested.
nonisolated enum GroupRules {
    static func members(of devices: [Device]) -> [DeviceGroup.Member] {
        devices.map { DeviceGroup.Member(id: $0.id, name: $0.name) }
    }

    /// Remembers that `bundleID` was installed with the group; removes it from every other group.
    static func remember(bundleID: String, groupID: UUID, in groups: [DeviceGroup]) -> [DeviceGroup] {
        groups.map { group in
            var copy = group
            if group.id == groupID { copy.bundleIDs.insert(bundleID) } else { copy.bundleIDs.remove(bundleID) }
            return copy
        }
    }

    /// The group a batch should be remembered for: the group the user applied, when the batch
    /// installed only to its members.
    static func groupToRemember(activeGroupID: UUID?, groups: [DeviceGroup], installedIDs: Set<String>) -> UUID? {
        guard let activeGroupID, !installedIDs.isEmpty,
              let group = groups.first(where: { $0.id == activeGroupID }),
              installedIDs.isSubset(of: group.memberIDs) else { return nil }
        return group.id
    }

    /// Members that are not connected now, for the "offline" note.
    static func offlineMembers(of group: DeviceGroup, listed: [Device]) -> [DeviceGroup.Member] {
        let listedIDs = Set(listed.map(\.id))
        return group.members.filter { !listedIDs.contains($0.id) }
    }

    static func decode(_ data: Data?) -> [DeviceGroup] {
        data.flatMap { try? JSONDecoder().decode([DeviceGroup].self, from: $0) } ?? []
    }
}
