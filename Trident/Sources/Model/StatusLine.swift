//
//  StatusLine.swift
//  Trident
//

import Foundation

/// One message for the target bar's second line.
nonisolated struct StatusItem: Equatable, Sendable {
    /// Lower comes first. Level 1 hides the others behind "+N".
    nonisolated enum Level: Int, Comparable, Sendable {
        /// Why Install is unavailable.
        case blocking = 1
        /// Devices that will be skipped, or failed.
        case attention = 2
        /// The build changed (resumed check, mixed builds). A retry onto a new build is level 2.
        case buildChanged = 3
        /// Basis, just built, imports: grey.
        case info = 4

        static func < (a: Level, b: Level) -> Bool { a.rawValue < b.rawValue }
    }

    nonisolated enum Action: Equatable, Sendable {
        case chooseApp
        case switchApp(bundleID: String)
        case useBuild(path: String)
    }

    var level: Level
    var isWarning: Bool
    var text: String
    var action: Action? = nil
    var actionTitle: String? = nil
    /// Position in the device table, so same-level items keep the table's order.
    var order = 0
}

/// What the line shows: the items in front, the rest behind "+N".
nonisolated struct ComposedStatus: Equatable, Sendable {
    var visible: [StatusItem]
    var overflow: [StatusItem]
    /// Any item is a warning: the whole line is orange and starts with one ⚠.
    var isWarning: Bool
}

/// The state the second line is written from. Names are display names, never UDIDs.
nonisolated struct StatusContext: Sendable {
    nonisolated enum BuildState: Equatable, Sendable {
        case ready(buildNumber: String)
        case missing
        case unreadable
    }

    var appName: String?
    var build: BuildState = .missing
    /// Another app's batch is running (S4).
    var otherAppInstalling: String?
    var isInstalling = false
    /// Nothing checked because the app was never installed (S7).
    var neverInstalled = false
    var checkedCount = 0
    var willInstall = 0
    /// Checked devices that are not connected, in table order.
    var offlineNames: [String] = []
    /// Checked devices stopped by a device problem or preflight, in table order.
    var blockedNames: [String] = []
    var failedNames: [String] = []
    /// Retry would install a newer build: (new, old) build numbers (S5).
    var retryNewBuild: (new: String, old: String)?
    /// Devices whose Install Anyway was for an older build (S6).
    var resumedOverrides: [(device: String, old: String)] = []
    /// After a retry with a new build: devices still on the old one (AF07).
    var mixedBuilds: (stillOld: [String], old: String, total: Int, new: String)?
    var justBuilt: String?
    var newerBuildElsewhere: (configuration: String, build: String, path: String)?
    /// The chosen group was last used for another app (AF13).
    var groupOtherApp: (appName: String, bundleID: String)?
    var importNotice: (groups: Int, apps: Int)?
}

/// Orders, merges and words the second line (spec §3.3–3.8, §5). Pure, unit tested.
nonisolated enum StatusLine {
    /// - Parameters:
    ///   - transient: the empty-⌘ message: shown alone while it lasts.
    ///   - maxVisible: how many items fit; the view picks it by width.
    static func compose(_ items: [StatusItem], transient: StatusItem? = nil, maxVisible: Int = 2) -> ComposedStatus {
        if let transient {
            return ComposedStatus(visible: [transient], overflow: [], isWarning: transient.isWarning)
        }
        let sorted = items.enumerated()
            .sorted { ($0.element.level, $0.element.order, $0.offset) < ($1.element.level, $1.element.order, $1.offset) }
            .map(\.element)
        let isWarning = sorted.contains { $0.isWarning }
        let blocking = sorted.filter { $0.level == .blocking }
        let front = blocking.isEmpty ? sorted : blocking
        let visible = Array(front.prefix(max(1, maxVisible)))
        let overflow = sorted.filter { item in !visible.contains(item) }
        return ComposedStatus(visible: visible, overflow: overflow, isWarning: isWarning)
    }

    /// Every message that applies now, unordered. Same-kind devices are merged into one item.
    static func items(_ c: StatusContext) -> [StatusItem] {
        var items: [StatusItem] = []
        func add(_ level: StatusItem.Level, warning: Bool, _ text: String,
                 action: StatusItem.Action? = nil, title: String? = nil, order: Int = 0) {
            items.append(StatusItem(level: level, isWarning: warning, text: text, action: action, actionTitle: title, order: order))
        }

        // Level 1, in the order of spec §3.3.
        guard let app = c.appName else {
            add(.blocking, warning: false, UIText.noApp)
            return items
        }
        switch c.build {
        case .missing: add(.blocking, warning: true, UIText.buildMissing(app), action: .chooseApp, title: UIText.chooseAppAction)
        case .unreadable: add(.blocking, warning: false, UIText.buildUnreadable)
        case .ready: break
        }
        if let other = c.otherAppInstalling {
            add(.blocking, warning: false, UIText.busyOtherApp(other))
        } else if c.isInstalling {
            add(.blocking, warning: false, UIText.busyThisApp)
        } else if c.willInstall == 0 {
            if c.checkedCount == 0 {
                add(.blocking, warning: false, c.neverInstalled ? UIText.neverInstalled(app) : UIText.noneChecked)
            } else if c.offlineNames.count == c.checkedCount {
                add(.blocking, warning: true, UIText.allOffline(UIText.names(c.offlineNames)))
            } else {
                add(.blocking, warning: true, UIText.allBlocked)
            }
        }

        // Level 2.
        let allOfflineShown = c.willInstall == 0 && c.checkedCount > 0 && c.offlineNames.count == c.checkedCount
        // Retrying would install a newer build (S5): said first, instead of the plain "failed".
        if let r = c.retryNewBuild {
            add(.attention, warning: true, UIText.retryNewBuild(app: app, new: r.new, old: r.old), order: -1)
        } else if !c.failedNames.isEmpty && !c.isInstalling {
            add(.attention, warning: true, UIText.failed(UIText.names(c.failedNames)), order: 0)
        }
        if !c.offlineNames.isEmpty && !allOfflineShown {
            add(.attention, warning: true, UIText.someOffline(UIText.names(c.offlineNames)), order: 1)
        }
        if !c.blockedNames.isEmpty {
            add(.attention, warning: true, UIText.preflightSkipped(UIText.names(c.blockedNames)), order: 2)
        }

        // Level 3.
        for (i, o) in c.resumedOverrides.enumerated() {
            let new = { if case .ready(let b) = c.build { return b }; return "" }()
            add(.buildChanged, warning: true, UIText.overrideResumed(app: app, new: new, device: o.device, old: o.old), order: i)
        }
        if let m = c.mixedBuilds, !m.stillOld.isEmpty {
            add(.buildChanged, warning: false, UIText.mixedBuilds(stillOld: UIText.names(m.stillOld), old: m.old, total: m.total, new: m.new))
        }

        // Level 4. "Just built" is already part of the level-3 sentences.
        if let built = c.justBuilt, c.retryNewBuild == nil, c.resumedOverrides.isEmpty {
            add(.info, warning: false, UIText.justBuilt(built))
        }
        if let newer = c.newerBuildElsewhere {
            add(.info, warning: false, UIText.newerBuildElsewhere(configuration: newer.configuration, build: newer.build),
                action: .useBuild(path: newer.path), title: UIText.switchAction)
        }
        if let g = c.groupOtherApp {
            add(.info, warning: false, UIText.groupUsedForOtherApp(otherApp: g.appName, currentApp: app),
                action: .switchApp(bundleID: g.bundleID), title: UIText.switchToAppAction(g.appName))
        }
        if let n = c.importNotice {
            add(.info, warning: false, UIText.imported(groups: n.groups, apps: n.apps))
        }
        return items
    }

    /// The message for ⌘<slot> when it has no app.
    static func emptySlotItem(slot: Int, resolution: SlotResolution) -> StatusItem? {
        switch resolution {
        case .app: return nil
        case .empty(let name): return StatusItem(level: .blocking, isWarning: true, text: UIText.emptySlot(slot, removed: name))
        case .neverUsed: return StatusItem(level: .blocking, isWarning: true, text: UIText.unusedSlot(slot))
        }
    }
}
