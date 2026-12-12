//
//  BuildIdentity.swift
//  Trident
//

import Foundation

/// One build of an app: a change of path, build time or `CFBundleVersion` is a new build.
nonisolated struct BuildIdentity: Codable, Hashable, Sendable {
    /// Standardized path of the .app.
    var path: String
    /// Modification time of `_CodeSignature/CodeResources` (see `AppBundleInfo.buildDate`).
    var buildDate: Date?
    /// `CFBundleVersion`.
    var buildNumber: String?

    init(path: String, buildDate: Date?, buildNumber: String?) {
        self.path = path
        self.buildDate = buildDate
        self.buildNumber = buildNumber
    }

    init(appURL: URL, info: AppBundleInfo) {
        self.init(path: appURL.standardizedFileURL.path, buildDate: info.buildDate, buildNumber: info.build)
    }
}
