//
//  BuildScanner.swift
//  Trident
//

import Foundation

/// A device build of an iOS app found in DerivedData.
nonisolated struct BuildCandidate: Identifiable, Equatable, Sendable {
    let appURL: URL
    let info: AppBundleInfo
    /// When signing finished (`_CodeSignature/CodeResources`).
    let buildDate: Date
    /// "Debug", "Release" or a custom configuration name, from `<Config>-iphoneos`.
    let configuration: String
    let projectName: String

    var id: String { appURL.path }
    var name: String { info.displayName ?? appURL.deletingPathExtension().lastPathComponent }
}

/// Finds recent device builds without walking all of DerivedData: only
/// `<root>/<project>-<hash>/Build/Products/<Config>-iphoneos/<App>.app` (fixed depth).
nonisolated enum BuildScanner {
    /// A build touched more recently than this is probably still being written; it is listed
    /// on a later scan.
    static let settleTime: TimeInterval = 3
    /// Newest builds kept per bundle id, so an app built often never pushes the others out.
    static let defaultLimit = 3

    struct Result: Equatable, Sendable {
        var builds: [BuildCandidate]
        /// True when a build was left out because it is still being written.
        var hasUnsettled = false
    }

    /// Xcode's DerivedData folder: the custom location when one is set in Xcode, else the default.
    static func derivedDataRoots() -> [URL] {
        var roots = [FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Developer/Xcode/DerivedData")]
        // NOT VERIFIED on a Mac with a custom location set (none was set where this was written).
        if let custom = CFPreferencesCopyAppValue("IDECustomDerivedDataLocation" as CFString, "com.apple.dt.Xcode" as CFString) as? String,
           !custom.isEmpty {
            roots.insert(URL(fileURLWithPath: (custom as NSString).expandingTildeInPath), at: 0)
        }
        return roots
    }

    /// Scans DerivedData-style roots (folders of `<project>-<hash>`). A root that has its own
    /// `Build/Products` (e.g. `xcodebuild -derivedDataPath`) is scanned as one project.
    /// - Parameter limit: builds kept per bundle id.
    static func scan(roots: [URL], now: Date, limit: Int = defaultLimit) -> Result {
        let fm = FileManager.default
        var result = Result(builds: [])
        var seen = Set<String>()

        for root in roots {
            var projectFolders = children(of: root)
            if fm.fileExists(atPath: root.appendingPathComponent("Build/Products").path) {
                projectFolders.insert(root, at: 0)
            }
            for folder in projectFolders {
                let products = folder.appendingPathComponent("Build/Products")
                for configFolder in children(of: products) where configFolder.lastPathComponent.hasSuffix("-iphoneos") {
                    for app in children(of: configFolder) where app.pathExtension == "app" {
                        guard seen.insert(app.standardizedFileURL.path).inserted else { continue }
                        switch candidate(app: app, projectFolder: folder, configFolder: configFolder, now: now) {
                        case .ready(let build): result.builds.append(build)
                        case .unsettled: result.hasUnsettled = true
                        case .notABuild: break
                        }
                    }
                }
            }
        }
        result.builds.sort { $0.buildDate > $1.buildDate }
        var kept: [String: Int] = [:]
        result.builds = result.builds.filter { build in
            kept[build.info.bundleIdentifier, default: 0] += 1
            return kept[build.info.bundleIdentifier]! <= limit
        }
        return result
    }

    private enum Found {
        case ready(BuildCandidate)
        case unsettled
        case notABuild
    }

    private static func candidate(app: URL, projectFolder: URL, configFolder: URL, now: Date) -> Found {
        guard let info = try? AppBundleInfo.read(appURL: app), let signed = info.buildDate else {
            // No Info.plist or signature: half-written (recently changed) or not a signed build.
            let recent = modificationDate(of: app).map { now.timeIntervalSince($0) < settleTime } ?? false
            return recent ? .unsettled : .notABuild
        }
        let latest = max(signed, modificationDate(of: app) ?? signed)
        if now.timeIntervalSince(latest) < settleTime { return .unsettled }
        let configuration = String(configFolder.lastPathComponent.dropLast("-iphoneos".count))
        return .ready(BuildCandidate(appURL: app, info: info, buildDate: signed, configuration: configuration,
                                     projectName: projectName(of: projectFolder)))
    }

    /// From the DerivedData folder's `info.plist` `WorkspacePath`, else its name without the hash.
    static func projectName(of folder: URL) -> String {
        if let data = try? Data(contentsOf: folder.appendingPathComponent("info.plist")),
           let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
           let workspace = plist["WorkspacePath"] as? String, !workspace.isEmpty {
            return URL(fileURLWithPath: workspace).deletingPathExtension().lastPathComponent
        }
        let name = folder.lastPathComponent
        if let dash = name.lastIndex(of: "-") {
            let hash = name[name.index(after: dash)...]
            if hash.count >= 20, hash.allSatisfy({ $0.isLowercase && $0.isLetter }) {
                return String(name[..<dash])
            }
        }
        return name
    }

    private static func children(of url: URL) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])) ?? []
    }

    private static func modificationDate(of url: URL) -> Date? {
        (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date
    }
}
