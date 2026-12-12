import Foundation
import Testing
@testable import Trident

/// The target bar's second line: order, merging and colour (spec §3.3–3.8, design QA order).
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
        let composed = StatusLine.compose([item(.info, "i"), item(.skipped, "b", order: 1), item(.skipped, "a", order: 0),
                                           item(.failure, "f"), item(.blocking, "x"), item(.decision, "d")])
        #expect(composed.items.map(\.text) == ["d", "x", "f", "a", "b", "i"])
    }

    @Test func oneOrangeItemMakesTheWholeLineOrange() {
        #expect(StatusLine.compose([item(.info, "grey"), item(.skipped, "orange", warning: true)]).isWarning)
        #expect(!StatusLine.compose([item(.info, "grey")]).isWarning)
        // An orange item at the end of the line still colours the whole line.
        #expect(StatusLine.compose([item(.blocking, "x"), item(.skipped, "o", warning: true)]).isWarning)
    }

    /// No "+N": every message is on the line, in order, whatever the text length or language,
    /// so English and Traditional Chinese show the same messages (AF05 showed +2 vs +1).
    @Test func everyMessageIsOnTheLineWhateverItsLength() {
        let short = [item(.skipped, "D", warning: true), item(.failure, "A"), item(.info, "i")]
        let long = short.map { var l = $0; l.text = String(repeating: l.text, count: 80); return l }
        #expect(StatusLine.compose(short).items.map(\.level) == [.failure, .skipped, .info])
        #expect(StatusLine.compose(long).items.map(\.level) == StatusLine.compose(short).items.map(\.level))
        #expect(StatusLine.compose(short).fullText == "A · D · i")
    }

    /// zh-Hant: no "。 ·" where two sentences are joined; the last one keeps its "。".
    @Test func chineseSentencesAreJoinedWithoutTheFullStop() {
        let composed = StatusLine.compose([item(.decision, "Lumen 剛建置 (319)。上一批是 (318)：重試會改裝 319。"),
                                           item(.skipped, "測試機 D 被預檢擋下"), item(.info, "剛建置 (319)。")])
        #expect(composed.fullText == "Lumen 剛建置 (319)。上一批是 (318)：重試會改裝 319 · 測試機 D 被預檢擋下 · 剛建置 (319)。")
        #expect(!composed.fullText.contains("。 ·"))
    }

    @Test func aBlockingReasonComesBeforeSkippedDevicesAndInfo() {
        let composed = StatusLine.compose([item(.skipped, "offline", warning: true), item(.blocking, "no build"),
                                           item(.info, "just built")])
        #expect(composed.items.map(\.text) == ["no build", "offline", "just built"])
    }

    /// AF08: after a new build, the resumed check is said first, before the preflight name.
    @Test func af08ResumedCheckComesBeforeThePreflightName() {
        let composed = StatusLine.compose(StatusLine.items(context {
            $0.build = .ready(buildNumber: "319"); $0.checkedCount = 3; $0.willInstall = 2
            $0.blockedNames = ["Test D"]; $0.resumedOverrides = [("Test D", "318")]; $0.justBuilt = "319" }))
        #expect(composed.items.map(\.text) == [
            "Lumen was just built (319) · Install Anyway on Test D was for 318 only; the check is back on",
            "Test D stopped by the preflight check"])
    }

    /// AF13: a group last used for another app asks first (M2), before not-connected names.
    @Test func af13GroupQuestionComesBeforeNotConnected() {
        let composed = StatusLine.compose(StatusLine.items(context {
            $0.checkedCount = 2; $0.willInstall = 1; $0.offlineNames = ["Test D"]; $0.justBuilt = "318"
            $0.groupOtherApp = ("Tidepool", "com.example.tidepool") }))
        #expect(composed.items.map(\.level) == [.decision, .skipped, .info])
        #expect(composed.items.first?.action == .switchApp(bundleID: "com.example.tidepool"))
        #expect(composed.items.first?.text == "This group last installed Tidepool. To install Lumen anyway, just press Install.")
    }

    /// AF05: a failure and its next step come before the preflight-skipped name.
    @Test func af05FailureComesBeforeThePreflightName() {
        let composed = StatusLine.compose(StatusLine.items(context {
            $0.checkedCount = 3; $0.willInstall = 2; $0.failedNames = ["Test A"]; $0.blockedNames = ["Test D"] }))
        #expect(composed.items.map(\.text) == ["Test A failed: see the row, then Retry", "Test D stopped by the preflight check"])
    }

    @Test func theEmptySlotMessageIsShownAlone() throws {
        let slot = try #require(StatusLine.emptySlotItem(slot: 3, resolution: .empty(removedName: "Orbit Notes")))
        let composed = StatusLine.compose([item(.blocking, "x"), item(.info, "y")], transient: slot)
        #expect(composed.items == [slot])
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
        #expect(items[0].level == .skipped)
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
        #expect(items.map(\.level) == [.decision])       // "just built" is not repeated
        #expect(items[0].text == "Lumen was just built (319). The last batch was (318): retrying installs 319.")
        // It replaces the plain "failed" message and comes before other skipped devices.
        let both = StatusLine.compose(StatusLine.items(context {
            $0.retryNewBuild = ("319", "318"); $0.failedNames = ["Test A"]; $0.checkedCount = 3; $0.blockedNames = ["Test D"] }))
        #expect(both.items.first?.text.hasPrefix("Lumen was just built (319)") == true)
        #expect(both.items.dropFirst().map(\.text) == ["Test D stopped by the preflight check"])
    }

    @Test func s6ResumedCheckNamesTheDeviceAndTheOldBuild() {
        let items = StatusLine.items(context { $0.build = .ready(buildNumber: "319"); $0.resumedOverrides = [("Test D", "318")] })
        #expect(items.map(\.level) == [.decision])
        #expect(items[0].text == "Lumen was just built (319) · Install Anyway on Test D was for 318 only; the check is back on")
    }

    /// AF07: devices still on the old build after a retry are an orange warning (line starts with ⚠).
    @Test func af07MixedBuildsIsAWarning() {
        let composed = StatusLine.compose(StatusLine.items(context {
            $0.build = .ready(buildNumber: "319"); $0.mixedBuilds = (["Test B"], "318", 2, "319") }))
        #expect(composed.isWarning)
        #expect(composed.items.map(\.text) == ["Test B still on (318). Install updates both to 319."])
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
        #expect(items.map(\.level) == [.decision])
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
