//
//  LastBatch.swift
//  AppDeployX
//

import Foundation

/// What the last batch installed where, for "Install Again" (⌘R) after a rebuild.
/// Stored in UserDefaults on this Mac only.
nonisolated struct LastBatch: Codable, Equatable, Sendable {
    var appPath: String
    /// Devices the batch tried to install to (skipped devices excluded).
    var deviceIDs: [String]

    var appURL: URL { URL(fileURLWithPath: appPath) }

    /// Why "Install Again" can't run, or nil when it can.
    func unavailableReason(appExists: Bool, listedDeviceIDs: Set<String>, isBusy: Bool) -> String? {
        if isBusy { return "An install is in progress." }
        if !appExists { return "The last app is no longer at \(appPath). Build it again or choose another app." }
        if !deviceIDs.contains(where: listedDeviceIDs.contains) { return "None of the last batch's devices is connected." }
        return nil
    }

    static func decode(_ data: Data?) -> LastBatch? {
        data.flatMap { try? JSONDecoder().decode(LastBatch.self, from: $0) }
    }

    func encoded() -> Data? { try? JSONEncoder().encode(self) }
}
