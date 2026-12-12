//
//  LastBatch.swift
//  Trident
//

import Foundation

/// AppDeployX 1.2's single global last batch. Only read when migrating to per-app
/// records (`SettingsMigration`); 1.3 keeps an `AppBatchRecord` per app instead.
nonisolated struct LastBatch: Codable, Equatable, Sendable {
    var appPath: String
    /// Devices the batch tried to install to (skipped devices excluded).
    var deviceIDs: [String]

    var appURL: URL { URL(fileURLWithPath: appPath) }

    static func decode(_ data: Data?) -> LastBatch? {
        data.flatMap { try? JSONDecoder().decode(LastBatch.self, from: $0) }
    }

    func encoded() -> Data? { try? JSONEncoder().encode(self) }
}
