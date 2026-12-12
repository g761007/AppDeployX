//
//  AppState+Groups.swift
//  Trident
//

import Foundation

extension AppState {
    /// The group whose members are checked now, while the checks were not edited.
    var activeGroupID: UUID? {
        guard !selection.isEdited else { return nil }
        switch selection.basis {
        case .group(let id): return id
        case .lastBatch(let id): return id
        case .none: return nil
        }
    }

    var activeGroup: DeviceGroup? { groups.first { $0.id == activeGroupID } }

    /// Chosen in the target bar's device menu: only the current app's checks change, never
    /// the app. A group last used for another app only offers that app (spec §3.10).
    func applyGroup(_ group: DeviceGroup) {
        guard !isInstalling, let bundleID = currentBundleID else { return }
        selection = TargetRules.apply(group)
        groupOtherApp = TargetRules.otherAppOfGroup(group, currentBundleID: bundleID)
            .flatMap { roster.entry($0) != nil ? $0 : nil }
    }

    /// New group from the checked devices (connected or not).
    func createGroup(named name: String) {
        let ids = checkedDeviceIDs.sorted()
        guard !ids.isEmpty else { return }
        let group = DeviceGroup(name: name, members: ids.map { DeviceGroup.Member(id: $0, name: deviceName($0)) })
        groups.append(group)
        if !selection.isEdited, case .lastBatch = selection.basis {
            selection.basis = .lastBatch(matchingGroupID: TargetRules.matchingGroup(selection.checked, groups))
        } else {
            selection = TargetSelection(checked: selection.checked, basis: .group(group.id))
        }
        appendLog("Created group \"\(name)\" with \(ids.count) device(s).")
    }

    /// Replaces the group's members with the checked devices.
    func updateGroupMembers(_ id: UUID) {
        let ids = checkedDeviceIDs.sorted()
        guard !ids.isEmpty, let i = groups.firstIndex(where: { $0.id == id }) else { return }
        groups[i].members = ids.map { DeviceGroup.Member(id: $0, name: deviceName($0)) }
    }

    func renameGroup(_ id: UUID, to name: String) {
        guard let i = groups.firstIndex(where: { $0.id == id }) else { return }
        groups[i].name = name
    }

    func deleteGroup(_ id: UUID) {
        groups.removeAll { $0.id == id }
    }

    /// When a batch starts with a group's devices only, the group remembers the app.
    func rememberGroup(for bundleID: String, installedIDs: Set<String>) {
        if let groupID = GroupRules.groupToRemember(activeGroupID: activeGroupID, groups: groups, installedIDs: installedIDs) {
            groups = GroupRules.remember(bundleID: bundleID, groupID: groupID, in: groups)
        }
    }
}
