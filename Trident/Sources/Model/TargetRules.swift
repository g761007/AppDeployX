//
//  TargetRules.swift
//  Trident
//

import Foundation

/// Where the current checks came from (shown in the device table header).
nonisolated enum TargetBasis: Equatable, Sendable {
    /// Nothing to start from: the app was never installed. Nothing is checked automatically.
    case none
    /// The app's last batch; `matchingGroupID` when it is exactly a group's members.
    case lastBatch(matchingGroupID: UUID?)
    /// A group the user chose (or the group remembered for the app when it has no last batch).
    case group(UUID)
}

/// The checked devices of the current app and why they are checked.
nonisolated struct TargetSelection: Equatable, Sendable {
    /// May include devices that are not connected now: they stay checked and are skipped.
    var checked: Set<String>
    var basis: TargetBasis
    /// True once the user changed the checks by hand; "Revert" undoes only that.
    var isEdited = false
}

/// Which devices are checked for an app. Pure, unit tested.
///
/// 1.3 rules (spec §3.1): choosing an app replaces every check with that app's last batch,
/// offline devices included; the last batch beats groups; with neither, nothing is checked.
/// Checks never carry over from the previous app.
nonisolated enum TargetRules {
    static func onSwitch(to bundleID: String, records: [String: AppBatchRecord], groups: [DeviceGroup]) -> TargetSelection {
        if let record = records[bundleID], !record.results.isEmpty {
            let ids = Set(record.deviceIDs)
            return TargetSelection(checked: ids, basis: .lastBatch(matchingGroupID: matchingGroup(ids, groups)))
        }
        if let group = groups.first(where: { $0.bundleIDs.contains(bundleID) }) {
            return TargetSelection(checked: group.memberIDs, basis: .group(group.id))
        }
        return TargetSelection(checked: [], basis: .none)
    }

    /// The user checked or unchecked one device.
    static func toggle(_ deviceID: String, in selection: TargetSelection) -> TargetSelection {
        var s = selection
        if s.checked.contains(deviceID) { s.checked.remove(deviceID) } else { s.checked.insert(deviceID) }
        s.isEdited = true
        return s
    }

    /// The user chose a group: only the current app's checks change, never the app.
    static func apply(_ group: DeviceGroup) -> TargetSelection {
        TargetSelection(checked: group.memberIDs, basis: .group(group.id))
    }

    /// "Revert": back to what the basis says, undoing manual changes only.
    static func revert(_ selection: TargetSelection, bundleID: String, records: [String: AppBatchRecord],
                       groups: [DeviceGroup]) -> TargetSelection {
        switch selection.basis {
        case .lastBatch, .none:
            return onSwitch(to: bundleID, records: records, groups: groups)
        case .group(let id):
            // A group picked as it is: "revert" goes back to the app's last batch (M9, AF13).
            guard selection.isEdited, let group = groups.first(where: { $0.id == id }) else {
                return onSwitch(to: bundleID, records: records, groups: groups)
            }
            return apply(group)
        }
    }

    /// The selection to show at launch for saved checks: the last batch when they match it,
    /// else a manual change of whatever the app starts from.
    static func restore(checked: Set<String>, bundleID: String, records: [String: AppBatchRecord],
                        groups: [DeviceGroup]) -> TargetSelection {
        var start = onSwitch(to: bundleID, records: records, groups: groups)
        if start.checked != checked {
            start.checked = checked
            start.isEdited = true
        }
        return start
    }

    /// The new record after a batch started: the devices it tried (skipped excluded).
    static func record(bundleID: String, startedAt: Date, attempted: [DeviceResult]) -> AppBatchRecord {
        AppBatchRecord(bundleID: bundleID, startedAt: startedAt, results: attempted)
    }

    /// The group whose members are exactly these devices, for "(= group QA)".
    static func matchingGroup(_ ids: Set<String>, _ groups: [DeviceGroup]) -> UUID? {
        guard !ids.isEmpty else { return nil }
        return groups.first { $0.memberIDs == ids }?.id
    }

    /// A group last used for another app: the app to offer switching to, else nil.
    static func otherAppOfGroup(_ group: DeviceGroup, currentBundleID: String) -> String? {
        guard !group.bundleIDs.contains(currentBundleID) else { return nil }
        return group.bundleIDs.sorted().first
    }
}
