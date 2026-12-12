//
//  Updater.swift
//  Trident
//
//  Sparkle in-app updates. Kept independent of the window layout: the only
//  hookup is the "Check for Updates…" command in TridentApp.swift.
//

import SwiftUI
import Combine
import Sparkle

/// Owns Sparkle's standard updater. The updater is started only when Info.plist
/// carries a real `SUPublicEDKey`; with the repository placeholder (development
/// builds before the owner's key is added) it stays stopped and the menu item is disabled.
final class AppUpdater {
    /// Must match the placeholder in Config/Trident-Info.plist; scripts/release.sh refuses to build while it is present.
    static let placeholderPublicKey = "REPLACE_WITH_SPARKLE_PUBLIC_ED_KEY"

    let controller: SPUStandardUpdaterController

    init(bundle: Bundle = .main) {
        let key = bundle.object(forInfoDictionaryKey: "SUPublicEDKey") as? String
        let hasRealKey = !(key ?? "").isEmpty && key != Self.placeholderPublicKey
        // The unit tests' host and Debug UI fixtures never start Sparkle (no update prompts).
        let isFixture = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)["UIFixture"] != nil
        controller = SPUStandardUpdaterController(startingUpdater: hasRealKey && !SettingsStore.isTestHost && !isFixture,
                                                  updaterDelegate: nil, userDriverDelegate: nil)
    }

    var updater: SPUUpdater { controller.updater }
}

/// Mirrors `SPUUpdater.canCheckForUpdates` so the menu item enables and disables itself.
final class CheckForUpdatesViewModel: ObservableObject {
    @Published var canCheckForUpdates = false

    init(updater: SPUUpdater) {
        updater.publisher(for: \.canCheckForUpdates)
            .assign(to: &$canCheckForUpdates)
    }
}

/// The "Check for Updates…" menu item.
struct CheckForUpdatesView: View {
    @ObservedObject private var viewModel: CheckForUpdatesViewModel
    private let updater: SPUUpdater

    init(updater: SPUUpdater) {
        self.updater = updater
        self.viewModel = CheckForUpdatesViewModel(updater: updater)
    }

    var body: some View {
        Button("Check for Updates…", action: updater.checkForUpdates)
            .disabled(!viewModel.canCheckForUpdates)
    }
}
