import Foundation
import Testing
@testable import Trident

/// Every test uses throwaway suites: never the real com.tw.AppDeployX or Trident domains.
@Suite(.serialized)
struct LegacyImportTests {
    /// A fake AppDeployX 1.2 domain with every kind of key it wrote.
    func makeLegacy(groups: Data? = nil) throws -> SettingsStore {
        let legacy = SettingsStore.temporary()
        let d = legacy.defaults
        let group = DeviceGroup(name: "QA", members: [.init(id: "D1", name: "Test A")], bundleIDs: ["com.example.lumen"])
        d.set(try groups ?? JSONEncoder().encode([group]), forKey: "DeviceGroups")
        d.set(["com.example.lumen": ["D1", "D2"]], forKey: "LastTargetsByBundleID")
        d.set(["D1"], forKey: "CheckedDeviceIDs")
        d.set(["/tmp/builds"], forKey: "BuildSearchFolders")
        d.set(true, forKey: "LaunchAfterInstall")
        d.set(2, forKey: "MaxConcurrentInstalls")
        d.set("/tmp/Lumen.app", forKey: "LastAppBundlePath")
        d.set(["/tmp/Lumen.app", "/tmp/Quill.app"], forKey: "RecentAppBundlePaths")
        d.set(LastBatch(appPath: "/tmp/Lumen.app", deviceIDs: ["D1"]).encoded(), forKey: "LastBatch")
        d.set("ios-deploy", forKey: "ForceBackend")
        d.set(true, forKey: "LogDrawerExpanded")
        d.set("0 0 900 600", forKey: "NSWindow Frame main")
        d.set(true, forKey: "SUEnableAutomaticChecks")
        return legacy
    }

    func domain(_ store: SettingsStore) -> [String: Any] {
        UserDefaults.standard.persistentDomain(forName: store.suiteName!) ?? [:]
    }

    @Test func withoutOldSettingsNothingIsWrittenButTheDoneFlag() throws {
        let new = SettingsStore.temporary()
        defer { new.removeAll() }
        let report = try #require(LegacyImport.run(legacy: nil, into: new.defaults))
        #expect(report == LegacyImport.Report())
        #expect(Set(domain(new).keys) == [LegacyImport.doneKey])
    }

    @Test func copiesTheListedKeysOnly() throws {
        let legacy = try makeLegacy(), new = SettingsStore.temporary()
        defer { legacy.removeAll(); new.removeAll() }
        let report = try #require(LegacyImport.run(legacy: LegacyImport.readLegacyDomain(named: legacy.suiteName!), into: new.defaults))
        #expect(Set(report.copied) == Set(LegacyImport.keys.map(\.name)))
        #expect(report.groupCount == 1)
        #expect(new.defaults.stringArray(forKey: "CheckedDeviceIDs") == ["D1"])
        #expect(new.defaults.dictionary(forKey: "LastTargetsByBundleID") as? [String: [String]] == ["com.example.lumen": ["D1", "D2"]])
        #expect(new.defaults.integer(forKey: "MaxConcurrentInstalls") == 2)
        #expect(GroupRules.decode(new.defaults.data(forKey: "DeviceGroups")).map(\.name) == ["QA"])
        for skipped in ["ForceBackend", "LogDrawerExpanded", "NSWindow Frame main", "SUEnableAutomaticChecks"] {
            #expect(new.defaults.object(forKey: skipped) == nil, "\(skipped) must not be imported")
        }
    }

    @Test func neverOverwritesAValueTheNewDomainAlreadyHas() throws {
        let legacy = try makeLegacy(), new = SettingsStore.temporary()
        defer { legacy.removeAll(); new.removeAll() }
        new.defaults.set(["NEW"], forKey: "CheckedDeviceIDs")
        new.defaults.set(false, forKey: "LaunchAfterInstall")
        let report = try #require(LegacyImport.run(legacy: domain(legacy), into: new.defaults))
        #expect(Set(report.keptExisting) == ["CheckedDeviceIDs", "LaunchAfterInstall"])
        #expect(new.defaults.stringArray(forKey: "CheckedDeviceIDs") == ["NEW"])
        #expect(new.defaults.bool(forKey: "LaunchAfterInstall") == false)
    }

    @Test func runsOnlyOnce() throws {
        let legacy = try makeLegacy(), new = SettingsStore.temporary()
        defer { legacy.removeAll(); new.removeAll() }
        #expect(LegacyImport.run(legacy: domain(legacy), into: new.defaults) != nil)
        new.defaults.set(["CHANGED"], forKey: "CheckedDeviceIDs")
        new.defaults.removeObject(forKey: "LastAppBundlePath")
        #expect(LegacyImport.run(legacy: domain(legacy), into: new.defaults) == nil)
        #expect(new.defaults.stringArray(forKey: "CheckedDeviceIDs") == ["CHANGED"])
        #expect(new.defaults.string(forKey: "LastAppBundlePath") == nil)   // not imported again
    }

    @Test func theOldDomainIsLeftExactlyAsItWas() throws {
        let legacy = try makeLegacy(), new = SettingsStore.temporary()
        defer { legacy.removeAll(); new.removeAll() }
        let before = domain(legacy) as NSDictionary
        _ = LegacyImport.run(legacy: LegacyImport.readLegacyDomain(named: legacy.suiteName!), into: new.defaults)
        #expect(domain(legacy) as NSDictionary == before)
    }

    @Test func corruptGroupsAreRejectedAndTheRestIsStillCopied() throws {
        let legacy = try makeLegacy(groups: Data("not json".utf8)), new = SettingsStore.temporary()
        defer { legacy.removeAll(); new.removeAll() }
        legacy.defaults.set("not a list", forKey: "RecentAppBundlePaths")
        let report = try #require(LegacyImport.run(legacy: domain(legacy), into: new.defaults))
        #expect(Set(report.rejected) == ["DeviceGroups", "RecentAppBundlePaths"])
        #expect(new.defaults.object(forKey: "DeviceGroups") == nil)
        #expect(new.defaults.object(forKey: "RecentAppBundlePaths") == nil)
        #expect(new.defaults.stringArray(forKey: "CheckedDeviceIDs") == ["D1"])
        #expect(report.groupCount == 0)
    }

    @MainActor @Test func appStateReadsImportedValuesFromItsInjectedStore() throws {
        let legacy = try makeLegacy(), new = SettingsStore.temporary()
        defer { legacy.removeAll(); new.removeAll() }
        _ = LegacyImport.run(legacy: domain(legacy), into: new.defaults)
        let state = AppState(settings: new)
        // The 1.2 targets became Lumen's last batch (migration ran on the injected store).
        #expect(state.records["com.example.lumen"]?.deviceIDs == ["D1", "D2"])
        #expect(new.defaults.integer(forKey: SettingsMigration.schemaKey) == SettingsMigration.currentVersion)
        #expect(state.launchAfterInstall)
        #expect(state.groups.map(\.name) == ["QA"])
        state.launchAfterInstall = false
        #expect(new.defaults.bool(forKey: "LaunchAfterInstall") == false)
        #expect(state.settings.suiteName == new.suiteName)
    }
}
