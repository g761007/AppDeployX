import Foundation
import Testing
@testable import AppDeployX

struct NewBuildRuleTests {
    let t0 = Date(timeIntervalSince1970: 1_000_000)

    func build(_ bundleID: String, path: String, at offset: TimeInterval) -> BuildCandidate {
        BuildCandidate(appURL: URL(fileURLWithPath: path), info: AppBundleInfo(bundleIdentifier: bundleID, displayName: nil),
                       buildDate: t0.addingTimeInterval(offset), configuration: "Debug", projectName: "P")
    }

    func selected(_ bundleID: String, builtAt offset: TimeInterval?) -> AppBundleInfo {
        var info = AppBundleInfo(bundleIdentifier: bundleID, displayName: nil)
        info.buildDate = offset.map { t0.addingTimeInterval($0) }
        return info
    }

    @Test func showsANewerBuildOfTheSelectedAppOnly() {
        let builds = [build("com.other", path: "/o/Other.app", at: 500),
                      build("com.app", path: "/d/App.app", at: 100),
                      build("com.app", path: "/r/App.app", at: 50)]
        #expect(NewBuildRule.banner(builds: builds, selected: selected("com.app", builtAt: 0), ignored: [])?.appURL.path == "/d/App.app")
        // Another project's new build never shows the banner.
        #expect(NewBuildRule.banner(builds: [builds[0]], selected: selected("com.app", builtAt: 0), ignored: []) == nil)
    }

    @Test func theSamePathRebuiltCountsAsNew() {
        let rebuilt = build("com.app", path: "/d/App.app", at: 60)
        #expect(NewBuildRule.banner(builds: [rebuilt], selected: selected("com.app", builtAt: 0), ignored: []) == rebuilt)
        // Not newer than what is chosen: no banner.
        #expect(NewBuildRule.banner(builds: [rebuilt], selected: selected("com.app", builtAt: 60), ignored: []) == nil)
    }

    @Test func ignoredBuildStaysHiddenUntilTheNextBuild() {
        let first = build("com.app", path: "/d/App.app", at: 60)
        let ignored: Set = [NewBuildRule.key(first)]
        #expect(NewBuildRule.banner(builds: [first], selected: selected("com.app", builtAt: 0), ignored: ignored) == nil)
        let second = build("com.app", path: "/d/App.app", at: 120)
        #expect(NewBuildRule.banner(builds: [second], selected: selected("com.app", builtAt: 0), ignored: ignored) == second)
    }

    @Test func noSelectedAppNoBanner() {
        #expect(NewBuildRule.banner(builds: [build("com.app", path: "/d/App.app", at: 60)], selected: nil, ignored: []) == nil)
    }
}

struct BuildWatcherPathTests {
    @Test(arguments: [
        ("/Users/x/Library/Developer/Xcode/DerivedData/App-abc/Build/Products/Debug-iphoneos/App.app/_CodeSignature/", true),
        ("/Users/x/Library/Developer/Xcode/DerivedData/App-abc/Build/Products/Debug-iphoneos/App.app", true),
        ("/Users/x/Library/Developer/Xcode/DerivedData/App-abc/Build/Products/release-iphoneos/", true),
        ("/Users/x/Library/Developer/Xcode/DerivedData/App-abc/Build/Products/Debug-iphonesimulator/App.app/", false),
        ("/Users/x/Library/Developer/Xcode/DerivedData/App-abc/Build/Intermediates.noindex/App.build/Debug-iphoneos/", false),
        ("/Users/x/Library/Developer/Xcode/DerivedData/App-abc/Build/Products/Debug-iphoneos/Kit.framework/", false),
        ("/Users/x/Library/Developer/Xcode/DerivedData/App-abc/Index.noindex/", false),
    ])
    func onlyDeviceBuildProductsTriggerARescan(path: String, expected: Bool) {
        #expect(BuildWatcher.isBuildProductPath(path) == expected)
    }
}

@MainActor
struct BuildWatcherTests {
    /// Real FSEvents on a temporary folder: a signed product appearing triggers one callback,
    /// a change elsewhere in the build folder does not.
    @Test func reportsChangesUnderDeviceBuildProducts() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("BuildWatcherTests-\(UUID().uuidString)")
            .resolvingSymlinksInPath()
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        var calls = 0
        let watcher = BuildWatcher { calls += 1 }
        watcher.start(paths: [root.path])
        defer { watcher.stop() }
        try await Task.sleep(for: .milliseconds(500))

        let intermediates = root.appendingPathComponent("App-x/Build/Intermediates.noindex/App.build/Debug-iphoneos")
        try FileManager.default.createDirectory(at: intermediates, withIntermediateDirectories: true)
        try Data().write(to: intermediates.appendingPathComponent("file.o"))
        try await Task.sleep(for: .seconds(3))
        #expect(calls == 0)

        let signature = root.appendingPathComponent("App-x/Build/Products/Debug-iphoneos/App.app/_CodeSignature")
        try FileManager.default.createDirectory(at: signature, withIntermediateDirectories: true)
        try Data().write(to: signature.appendingPathComponent("CodeResources"))
        for _ in 0..<20 where calls == 0 {
            try await Task.sleep(for: .milliseconds(500))
        }
        #expect(calls >= 1)
    }
}
