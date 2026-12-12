import Foundation
import Testing
@testable import Trident

/// The target bar's second line: order, merging, colour and "+N" (spec §3.3–3.8).
struct StatusLineTests {
    func item(_ level: StatusItem.Level, _ text: String, warning: Bool = false, order: Int = 0) -> StatusItem {
        StatusItem(level: level, isWarning: warning, text: text, order: order)
    }

    func context(_ change: (inout StatusContext) -> Void = { _ in }) -> StatusContext {
        var c = StatusContext(appName: "Lumen", build: .ready(buildNumber: "318"), checkedCount: 2, willInstall: 2)
        change(&c)
        return c
    }

    @Test func itemsAreOrderedByLevelThenTableOrder() {
        let composed = StatusLine.compose([item(.info, "i"), item(.attention, "b", order: 1), item(.attention, "a", order: 0),
                                           item(.buildChanged, "c")], maxVisible: 9)
        #expect(composed.visible.map(\.text) == ["a", "b", "c", "i"])
    }

    @Test func oneOrangeItemMakesTheWholeLineOrange() {
        #expect(StatusLine.compose([item(.info, "grey"), item(.attention, "orange", warning: true)]).isWarning)
        #expect(!StatusLine.compose([item(.info, "grey")]).isWarning)
        // An orange item behind "+N" still colours the line.
        #expect(StatusLine.compose([item(.blocking, "x"), item(.attention, "o", warning: true)]).isWarning)
    }

    @Test func aBlockingReasonPutsEverythingElseBehindPlusN() {
        let composed = StatusLine.compose([item(.attention, "offline", warning: true), item(.blocking, "no build"),
                                           item(.info, "just built")], maxVisible: 3)
        #expect(composed.visible.map(\.text) == ["no build"])
        #expect(composed.overflow.map(\.text) == ["offline", "just built"])
    }

    @Test func whatDoesNotFitGoesBehindPlusN() {
        let composed = StatusLine.compose([item(.attention, "a"), item(.buildChanged, "b"), item(.info, "c")], maxVisible: 2)
        #expect(composed.visible.map(\.text) == ["a", "b"])
        #expect(composed.overflow.map(\.text) == ["c"])
    }

    @Test func theEmptySlotMessageIsShownAlone() throws {
        let slot = try #require(StatusLine.emptySlotItem(slot: 3, resolution: .empty(removedName: "Orbit Notes")))
        let composed = StatusLine.compose([item(.blocking, "x"), item(.info, "y")], transient: slot)
        #expect(composed.visible == [slot])
        #expect(composed.overflow.isEmpty)
        #expect(slot.text == "⌘3 has no app (Orbit Notes was removed) · not switched, targets unchanged")
        #expect(StatusLine.emptySlotItem(slot: 1, resolution: .app(bundleID: "x")) == nil)
    }

    // MARK: Messages for S1–S8

    @Test func s7NeverInstalledExplainsWhyNothingIsChecked() {
        let items = StatusLine.items(context { $0.checkedCount = 0; $0.willInstall = 0; $0.neverInstalled = true })
        #expect(items.map(\.level) == [.blocking])
        #expect(items[0].text.hasPrefix("Lumen hasn't been installed yet"))
    }

    @Test func s3OfflineDevicesAreNamedInOneMergedItem() {
        let items = StatusLine.items(context { $0.checkedCount = 3; $0.offlineNames = ["Test C", "Test D"] })
        #expect(items.count == 1)
        #expect(items[0].level == .attention)
        #expect(items[0].isWarning)
        #expect(items[0].text == "Test C and Test D not connected · will be skipped")
    }

    @Test func s3AllCheckedOfflineIsTheBlockingReasonNotAlsoAWarning() {
        let items = StatusLine.items(context { $0.checkedCount = 1; $0.willInstall = 0; $0.offlineNames = ["Test C"] })
        #expect(items.map(\.level) == [.blocking])
        #expect(items[0].text == "Test C not connected. Connect to install.")
    }

    @Test func s4AnotherAppsBatchDisablesInstallHere() {
        let items = StatusLine.items(context { $0.otherAppInstalling = "Tidepool" })
        #expect(items.first?.level == .blocking)
        #expect(items.first?.text == "Tidepool is installing. Install is available when it finishes.")
    }

    @Test func s5RetryWithANewBuildSaysSoBeforeRetrying() {
        let items = StatusLine.items(context { $0.build = .ready(buildNumber: "319"); $0.retryNewBuild = ("319", "318"); $0.justBuilt = "319"; $0.failedNames = ["Test A"] })
        #expect(items.map(\.level) == [.attention])      // "just built" is not repeated
        #expect(items[0].text == "Lumen was just built (319). The last batch was (318): retrying installs 319.")
        // It replaces the plain "failed" message and comes before other skipped devices.
        let both = StatusLine.compose(StatusLine.items(context {
            $0.retryNewBuild = ("319", "318"); $0.failedNames = ["Test A"]; $0.checkedCount = 3; $0.blockedNames = ["Test D"] }), maxVisible: 1)
        #expect(both.visible.first?.text.hasPrefix("Lumen was just built (319)") == true)
        #expect(both.overflow.map(\.text) == ["Test D stopped by the preflight check"])
    }

    @Test func s6ResumedCheckNamesTheDeviceAndTheOldBuild() {
        let items = StatusLine.items(context { $0.build = .ready(buildNumber: "319"); $0.resumedOverrides = [("Test D", "318")] })
        #expect(items.map(\.level) == [.buildChanged])
        #expect(items[0].text == "Lumen was just built (319) · Install Anyway on Test D was for 318 only; the check is back on")
    }

    @Test func s1JustBuiltIsGreyInformation() {
        let items = StatusLine.items(context { $0.justBuilt = "319" })
        #expect(items.map(\.level) == [.info])
        #expect(!items[0].isWarning)
    }

    @Test func missingBuildOffersChooseApp() {
        let items = StatusLine.items(context { $0.build = .missing })
        #expect(items.first?.action == .chooseApp)
        #expect(items.first?.isWarning == true)
    }

    @Test func aGroupUsedForAnotherAppOnlyAsksAndOffersTheSwitch() {
        let items = StatusLine.items(context { $0.groupOtherApp = ("Tidepool", "com.example.tidepool") })
        #expect(items.map(\.level) == [.info])
        #expect(items[0].action == .switchApp(bundleID: "com.example.tidepool"))
    }

    @Test func noAppChosenIsTheOnlyMessage() {
        let items = StatusLine.items(StatusContext(appName: nil, offlineNames: ["Test C"]))
        #expect(items.map(\.text) == ["Choose an app, then choose devices."])
    }

    @Test func countsReadTheSameWayEverywhere() {
        #expect(UIText.idleCounts(.init(connected: 3, checked: 3, willInstall: 2, skipped: 1))
                == "3 connected · 3 checked: 2 will install · 1 skipped")
        var c = TargetCounts.Batch(); c.total = 3; c.installed = 2; c.skipped = 1
        #expect(UIText.batchCounts(c) == "3 devices: 2 installed · 1 skipped")
        #expect(UIText.notification(app: "Lumen 4.2.0 (318)", c) == "Lumen 4.2.0 (318): 2/3 installed · 1 skipped")
        #expect(UIText.mixedBuildsTag([("318", 1), ("319", 1)]) == "Mixed builds: 318 ×1 · 319 ×1")
    }
}
