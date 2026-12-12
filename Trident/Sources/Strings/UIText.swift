//
//  UIText.swift
//  Trident
//
//  Interface text built in code (status line, header, counts, notifications), in one place.
//  English is the development language; zh-Hant lives in Resources/Localizable.xcstrings.
//  Log lines stay English and are not localized.
//

import Foundation

nonisolated enum UIText {
    /// "Test A, Test B and Test C" in the user's language.
    static func names(_ names: [String]) -> String {
        names.formatted(.list(type: .and))
    }

    // MARK: Status line — level 1: why Install is unavailable

    static var noApp: String { String(localized: "Choose an app, then choose devices.") }
    static func buildMissing(_ app: String) -> String {
        String(localized: "Can't find a build of \(app). It may have been cleaned, or built to another folder. Install comes back when a build appears.")
    }
    static var chooseAppAction: String { String(localized: "Choose .app…") + " ⌘O" }
    static var buildUnreadable: String { String(localized: "The build is still being written. Wait a moment.") }
    static func neverInstalled(_ app: String) -> String {
        String(localized: "\(app) hasn't been installed yet, so nothing is checked. Check the devices to install to, then press Install; they will be remembered.")
    }
    static var noneChecked: String { String(localized: "Check at least one device.") }
    static func allOffline(_ names: String) -> String {
        String(localized: "\(names) not connected. Connect to install.")
    }
    static var allBlocked: String { String(localized: "None of the checked devices can install now. See the note in each row.") }
    static var busyThisApp: String { String(localized: "Installing. Wait for it to finish, or Cancel All (⌘.).") }
    static func busyOtherApp(_ app: String) -> String {
        String(localized: "\(app) is installing. Install is available when it finishes.")
    }

    // MARK: Level 2: devices that will be skipped or failed

    static func someOffline(_ names: String) -> String { String(localized: "\(names) not connected · will be skipped") }
    static func preflightSkipped(_ names: String) -> String { String(localized: "\(names) stopped by the preflight check") }
    static func failed(_ names: String) -> String { String(localized: "\(names) failed: see the row, then Retry") }

    // MARK: Level 3: the build changed

    static func retryNewBuild(app: String, new: String, old: String) -> String {
        String(localized: "\(app) was just built (\(new)). The last batch was (\(old)): retrying installs \(new).")
    }
    static func overrideResumed(app: String, new: String, device: String, old: String) -> String {
        String(localized: "\(app) was just built (\(new)) · Install Anyway on \(device) was for \(old) only; the check is back on")
    }
    static func mixedBuilds(stillOld: String, old: String, total: Int, new: String) -> String {
        if total == 2 { return String(localized: "\(stillOld) still on (\(old)). Install updates both to \(new).") }
        return String(localized: "\(stillOld) still on (\(old)). Install updates all \(total) to \(new).")
    }

    // MARK: Level 4: information

    static func justBuilt(_ build: String) -> String { String(localized: "Just built (\(build))") }
    static func newerBuildElsewhere(configuration: String, build: String) -> String {
        String(localized: "A newer \(configuration) build (\(build)) is available")
    }
    static var switchAction: String { String(localized: "Switch") }
    static func groupUsedForOtherApp(otherApp: String, currentApp: String) -> String {
        String(localized: "This group last installed \(otherApp). To install \(currentApp) anyway, just press Install.")
    }
    static func switchToAppAction(_ app: String) -> String { String(localized: "Switch to \(app)") }
    static func imported(groups: Int, apps: Int) -> String {
        String(localized: "Imported from AppDeployX: \(groups) groups, \(apps) apps")
    }

    // MARK: VoiceOver announcements (spec §6)

    static func announceSwitched(_ app: String, basis: String?) -> String {
        guard let basis else { return String(localized: "\(app), nothing checked") }
        return String(localized: "\(app), \(basis)")
    }
    static func announceBuild(_ build: String) -> String { String(localized: "Build is now \(build)") }
    static func announceResumed(_ device: String) -> String { String(localized: "Check resumed for \(device)") }

    // MARK: Empty ⌘ number (shown alone for about 4 seconds)

    static func emptySlot(_ slot: Int, removed: String) -> String {
        String(localized: "⌘\(slot) has no app (\(removed) was removed) · not switched, targets unchanged")
    }
    static func unusedSlot(_ slot: Int) -> String {
        String(localized: "⌘\(slot) has no app · not switched, targets unchanged")
    }

    // MARK: Device table header

    static func basisLastBatch(_ app: String) -> String { String(localized: "Based on \(app)'s last batch") }
    static func basisMatchingGroup(_ group: String) -> String { String(localized: "(= group \(group))") }
    static func basisGroup(_ group: String) -> String { String(localized: "Group \(group)") }
    static var basisEdited: String { String(localized: "Edited") }
    static func revertTo(_ app: String) -> String { String(localized: "Revert to \(app)'s last batch") }
    static var revertToGroup: String { String(localized: "Revert to the group") }

    /// Header counts when the app has no build: nothing can install (AF10).
    static func idleCountsNoBuild(connected: Int, checked: Int) -> String {
        String(localized: "\(connected) connected · \(checked) checked · no build, install disabled")
    }

    /// The app title's facts when its build is gone (AF10).
    static func lastSeenMeta(_ last: LastSeenBuild, now: Date = Date()) -> String {
        var parts = [last.versionText, last.configuration].compactMap { $0 }
        if let date = last.builtAt { parts.append(shortAgo(date, now: now)) }
        parts.append(String(localized: "path no longer exists"))
        return String(localized: "Last: \(parts.joined(separator: " · "))")
    }

    /// "16:45" today, else "2 wk ago" (abbreviated, so the sidebar stays narrow).
    static func shortAgo(_ date: Date, now: Date = Date()) -> String {
        if Calendar.current.isDate(date, inSameDayAs: now) { return date.formatted(date: .omitted, time: .shortened) }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        formatter.dateTimeStyle = .named
        return formatter.localizedString(for: date, relativeTo: now)
    }

    /// The sidebar row's second line: only the status when there is one, else version and time.
    static func sidebarSubtitle(versionText: String?, builtAt: Date?, hasBuild: Bool, installed: Bool,
                                now: Date = Date()) -> (text: String, isWarning: Bool) {
        if !hasBuild { return (String(localized: "Build not found"), true) }
        if !installed { return (String(localized: "Not installed yet"), false) }
        return ([versionText, builtAt.map { shortAgo($0, now: now) }].compactMap { $0 }.joined(separator: " · "), false)
    }

    static func idleCounts(_ c: TargetCounts.Idle) -> String {
        if c.skipped == 0 {
            return String(localized: "\(c.connected) connected · \(c.checked) checked: \(c.willInstall) will install")
        }
        return String(localized: "\(c.connected) connected · \(c.checked) checked: \(c.willInstall) will install · \(c.skipped) skipped")
    }
    static func batchCounts(_ c: TargetCounts.Batch) -> String {
        var parts = [String(localized: "\(c.installed) installed")]
        if c.failed > 0 { parts.append(String(localized: "\(c.failed) failed")) }
        if c.skipped > 0 { parts.append(String(localized: "\(c.skipped) skipped")) }
        if c.cancelled > 0 { parts.append(String(localized: "\(c.cancelled) cancelled")) }
        if c.installing > 0 { parts.append(String(localized: "\(c.installing) installing")) }
        if c.waiting > 0 { parts.append(String(localized: "\(c.waiting) waiting")) }
        return String(localized: "\(c.total) devices: \(parts.joined(separator: " · "))")
    }
    /// "Last batch: Lumen (317) · 2 devices: 2 installed · yesterday" (device count uses the plural rule).
    static func lastBatch(app: String, builds: String, devices: Int, installed: Int, when: String) -> String {
        let installedText = String(localized: "\(installed) installed")
        let counts = String(localized: "\(devices) devices: \(installedText)")
        return String(localized: "Last batch: \(app) (\(builds)) · \(counts) · \(when)")
    }
    /// A record imported from AppDeployX 1.2 has targets but no results.
    static func lastBatchImported(app: String, devices: Int) -> String {
        let count = String(localized: "\(devices) devices")
        return String(localized: "Last batch: \(app) · \(count) (from AppDeployX 1.2, no results)")
    }
    static func mixedBuildsTag(_ builds: [(build: String, count: Int)]) -> String {
        let list = builds.map { "\($0.build) ×\($0.count)" }.joined(separator: " · ")
        return String(localized: "Mixed builds: \(list)")
    }

    /// Notification: "Lumen 4.2.0 (318): 2/3 installed · 1 skipped".
    static func notification(app: String, _ c: TargetCounts.Batch) -> String {
        var text = String(localized: "\(app): \(c.installed)/\(c.total) installed")
        if c.failed > 0 { text += " · " + String(localized: "\(c.failed) failed") }
        if c.skipped > 0 { text += " · " + String(localized: "\(c.skipped) skipped") }
        if c.cancelled > 0 { text += " · " + String(localized: "\(c.cancelled) cancelled") }
        return text
    }
}
