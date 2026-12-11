//
//  AppState+Groups.swift
//  AppDeployX
//

import Foundation

extension AppState {
    var activeGroup: DeviceGroup? { groups.first { $0.id == activeGroupID } }

    /// Checks the group's connected members.
    func applyGroup(_ group: DeviceGroup) {
        checkedDeviceIDs = group.memberIDs.intersection(devices.map(\.id))
        activeGroupID = group.id
    }

    /// New group from the checked, connected devices.
    func createGroup(named name: String) {
        let members = devices.filter { checkedDeviceIDs.contains($0.id) }
        guard !members.isEmpty else { return }
        let group = DeviceGroup(name: name, members: GroupRules.members(of: members))
        groups.append(group)
        activeGroupID = group.id
        appendLog("Created group \"\(name)\" with \(members.count) device(s).")
    }

    /// Replaces the group's members with the checked, connected devices.
    func updateGroupMembers(_ id: UUID) {
        let members = devices.filter { checkedDeviceIDs.contains($0.id) }
        guard !members.isEmpty, let i = groups.firstIndex(where: { $0.id == id }) else { return }
        groups[i].members = GroupRules.members(of: members)
        activeGroupID = id
    }

    func renameGroup(_ id: UUID, to name: String) {
        guard let i = groups.firstIndex(where: { $0.id == id }) else { return }
        groups[i].name = name
    }

    func deleteGroup(_ id: UUID) {
        groups.removeAll { $0.id == id }
        if activeGroupID == id { activeGroupID = nil }
    }

    /// When an app is chosen, checks the devices remembered for it (its group, or its last targets).
    func applyRememberedDevices() {
        guard !isInstalling, let bundleID = appInfo?.bundleIdentifier,
              let result = GroupRules.autoCheck(bundleID: bundleID, groups: groups,
                                                lastTargets: lastTargetsByBundleID, listed: devices) else { return }
        checkedDeviceIDs = result.ids
        activeGroupID = result.groupID
        if let group = activeGroup {
            appendLog("Applied group \"\(group.name)\" for \(bundleID).")
        }
    }

    /// Called when a batch starts: remembers its devices for the app, and the app for the applied group.
    func rememberTargets(_ ids: [String]) {
        guard let bundleID = appInfo?.bundleIdentifier, !ids.isEmpty else { return }
        lastTargetsByBundleID[bundleID] = ids
        if let groupID = GroupRules.groupToRemember(activeGroupID: activeGroupID, groups: groups, installedIDs: Set(ids)) {
            groups = GroupRules.remember(bundleID: bundleID, groupID: groupID, in: groups)
        }
    }
}
