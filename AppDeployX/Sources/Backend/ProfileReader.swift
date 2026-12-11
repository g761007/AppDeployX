//
//  ProfileReader.swift
//  AppDeployX
//

import Foundation

/// Decodes an app's `embedded.mobileprovision` with `security cms -D` (no keychain access).
nonisolated enum ProfileReader {
    static let security = URL(fileURLWithPath: "/usr/bin/security")

    /// nil when the app has no embedded profile or it can't be decoded; preflight then skips the check.
    static func read(appURL: URL) async -> ProvisioningProfile? {
        let path = appURL.appendingPathComponent("embedded.mobileprovision").path
        guard FileManager.default.fileExists(atPath: path),
              let result = try? await ProcessRunner.run(executable: security, arguments: ["cms", "-D", "-i", path]),
              result.succeeded else { return nil }
        return ProvisioningProfile.parse(result.output)
    }
}
