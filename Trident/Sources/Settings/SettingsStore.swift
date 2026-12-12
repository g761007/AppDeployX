//
//  SettingsStore.swift
//  Trident
//

import Foundation

/// Where settings are kept: `UserDefaults.standard` in the app, a throwaway suite in tests
/// and when the app is the unit tests' host, so tests never touch real settings.
nonisolated struct SettingsStore: @unchecked Sendable {
    let defaults: UserDefaults
    /// The suite's name for a throwaway store, nil for the standard defaults.
    let suiteName: String?

    static let standard = SettingsStore(defaults: .standard, suiteName: nil)

    /// An empty store under `name` (default: a new unique name). Call `removeAll()` when done.
    static func temporary(name: String = "trident-tests.\(UUID().uuidString)") -> SettingsStore {
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return SettingsStore(defaults: defaults, suiteName: name)
    }

    /// Deletes a throwaway store's values. Does nothing for the standard defaults.
    func removeAll() {
        guard let suiteName else { return }
        defaults.removePersistentDomain(forName: suiteName)
        CFPreferencesAppSynchronize(suiteName as CFString)
        // The domain's file stays behind, empty, unless it is deleted too.
        let file = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Preferences/\(suiteName).plist")
        try? FileManager.default.removeItem(at: file)
    }

    /// True when the app runs as the host of the unit tests.
    static var isTestHost: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }
}
