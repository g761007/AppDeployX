//
//  AppState+Builds.swift
//  AppDeployX
//

import Foundation

extension AppState {
    var buildSearchRoots: [URL] {
        BuildScanner.derivedDataRoots() + extraBuildFolders.map { URL(fileURLWithPath: $0, isDirectory: true) }
    }

    /// Scans for recent device builds off the main thread. When a build is still being
    /// written, scans again once it has settled.
    func rescanBuilds() {
        let roots = buildSearchRoots
        Task {
            let result = await Task.detached(priority: .utility) {
                BuildScanner.scan(roots: roots, now: Date())
            }.value
            if recentBuilds != result.builds {
                recentBuilds = result.builds
            }
            if result.hasUnsettled && !isBuildRescanScheduled {
                isBuildRescanScheduled = true
                try? await Task.sleep(for: .seconds(BuildScanner.settleTime + 0.5))
                isBuildRescanScheduled = false
                rescanBuilds()
            }
        }
    }

    /// Watches the search folders so a finished Xcode build shows up without a manual rescan.
    func watchBuildFolders() {
        buildWatcher.start(paths: buildSearchRoots.map(\.path))
    }

    func ignoreNewBuild(_ build: BuildCandidate) {
        ignoredBuildKeys.insert(NewBuildRule.key(build))
    }

    /// From the banner, after the user clicks: chooses the new build and installs it to the
    /// last batch's devices.
    func installNewBuildToLastBatch(_ build: BuildCandidate) {
        guard let lastBatch, !isInstalling else { return }
        selectBuild(build)
        checkedDeviceIDs = Set(lastBatch.deviceIDs)
        installBatch()
    }

    func selectBuild(_ build: BuildCandidate) {
        selectApp(build.appURL, source: "recent build")
    }

    func addBuildFolder(_ url: URL) {
        guard !extraBuildFolders.contains(url.path) else { return }
        extraBuildFolders.append(url.path)
        rescanBuilds()
    }

    func removeBuildFolder(_ path: String) {
        extraBuildFolders.removeAll { $0 == path }
        rescanBuilds()
    }
}
