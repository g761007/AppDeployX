import Foundation
import Testing
@testable import Trident

/// S8: ⌘ numbers are fixed; removing an app never renumbers or reuses.
struct AppRosterTests {
    let now = Date(timeIntervalSince1970: 1_000_000)

    func roster(_ names: [String]) -> AppRoster {
        var roster = AppRoster()
        for name in names { roster.add(bundleID: "com.example.\(name.lowercased())", displayName: name, path: nil, now: now) }
        return roster
    }

    func slots(_ roster: AppRoster) -> [String: Int?] {
        Dictionary(uniqueKeysWithValues: roster.entries.map { ($0.displayName, $0.slot) })
    }

    @Test func appsGetNumbersInTheOrderTheyAreAdded() {
        let r = roster(["Lumen", "Tidepool", "Orbit Notes", "Quill"])
        #expect(r.entries.map(\.slot) == [1, 2, 3, 4])
        #expect(r.highestSlotEverUsed == 4)
    }

    @Test func removingAnAppLeavesAGapAndTheNextAppGetsHighestPlusOne() {
        var r = roster(["Lumen", "Tidepool", "Orbit Notes", "Quill"])
        r.remove(bundleID: "com.example.orbit notes")
        let added = r.add(bundleID: "com.example.nova", displayName: "Nova", path: nil, now: now)
        #expect(added.slot == 5)
        #expect(r.resolve(slot: 3) == .empty(removedName: "Orbit Notes"))
        #expect(slots(r) == ["Lumen": 1, "Tidepool": 2, "Quill": 4, "Nova": 5])   // nobody moved
    }

    @Test func removingTheHighestNumberStillDoesNotReuseIt() {
        var r = roster(["Lumen", "Tidepool", "Orbit Notes", "Quill"])
        r.remove(bundleID: "com.example.quill")
        #expect(r.add(bundleID: "com.example.nova", displayName: "Nova", path: nil, now: now).slot == 5)
        #expect(r.resolve(slot: 4) == .empty(removedName: "Quill"))
    }

    /// Owner decision 2026-12-12: an app removed and added back is a new app (highest + 1),
    /// never its old number. Fails if numbers are reused, even for the same app.
    @Test func theSameAppAddedBackGetsANewNumberNotItsOldOne() {
        var r = roster(["Lumen", "Tidepool", "Orbit Notes"])
        r.remove(bundleID: "com.example.tidepool")
        let back = r.add(bundleID: "com.example.tidepool", displayName: "Tidepool", path: nil, now: now)
        #expect(back.slot == 4)
        #expect(r.resolve(slot: 2) == .empty(removedName: "Tidepool"))
        #expect(r.resolve(slot: 4) == .app(bundleID: "com.example.tidepool"))
        #expect(r.entries.map(\.displayName) == ["Lumen", "Orbit Notes", "Tidepool"])   // added back = last
    }

    @Test func afterNineNewAppsHaveNoNumberAndNumbersAreNeverReused() {
        var r = roster((1...9).map { "App\($0)" })
        r.remove(bundleID: "com.example.app3")
        let tenth = r.add(bundleID: "com.example.app10", displayName: "App10", path: nil, now: now)
        #expect(tenth.slot == nil)
        #expect(r.resolve(slot: 3) == .empty(removedName: "App3"))
        #expect(r.highestSlotEverUsed == 9)
    }

    @Test func addingAnAppAlreadyListedKeepsItsNumberAndUpdatesItsPath() {
        var r = roster(["Lumen", "Tidepool"])
        let again = r.add(bundleID: "com.example.lumen", displayName: "Lumen", path: "/b/Lumen.app", now: now)
        #expect(again.slot == 1)
        #expect(r.entries.count == 2)
        #expect(r.entry("com.example.lumen")?.preferredPath == "/b/Lumen.app")
        #expect(r.highestSlotEverUsed == 2)
    }

    @Test func unusedNumbersResolveToNeverUsed() {
        #expect(roster(["Lumen"]).resolve(slot: 7) == .neverUsed)
    }

    @Test func rosterRoundTripsThroughData() throws {
        var r = roster(["Lumen", "Tidepool", "Quill"])
        r.remove(bundleID: "com.example.tidepool")
        #expect(AppRoster.decode(r.encoded()) == r)
        #expect(AppRoster.decode(Data("junk".utf8)) == nil)
    }

    @Test func buildIdentityChangesWithPathDateOrBuildNumber() {
        let base = BuildIdentity(path: "/a/Lumen.app", buildDate: now, buildNumber: "318")
        #expect(base != BuildIdentity(path: "/a/Lumen.app", buildDate: now.addingTimeInterval(1), buildNumber: "318"))
        #expect(base != BuildIdentity(path: "/a/Lumen.app", buildDate: now, buildNumber: "319"))
        #expect(base != BuildIdentity(path: "/b/Lumen.app", buildDate: now, buildNumber: "318"))
        #expect(base == BuildIdentity(path: "/a/Lumen.app", buildDate: now, buildNumber: "318"))
    }
}

/// AF15: with the sidebar collapsed, the title bar menu lists every app with its ⌘ number.
struct AppSwitchMenuTests {
    @Test func entriesShowTheirNumberAndTheCurrentOneIsTicked() {
        let t = Date(timeIntervalSince1970: 0)
        let lumen = AppEntry(id: "lumen", displayName: "Lumen", slot: 1, addedAt: t)
        let late = AppEntry(id: "late", displayName: "Late", slot: nil, addedAt: t)
        #expect(AppSwitchMenu.title(lumen, current: "lumen") == "✓ Lumen  ⌘1")
        #expect(AppSwitchMenu.title(lumen, current: nil) == "Lumen  ⌘1")
        #expect(AppSwitchMenu.title(late, current: "lumen") == "Late")
    }
}
