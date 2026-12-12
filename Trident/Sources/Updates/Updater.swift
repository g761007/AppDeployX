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
    /// Holds "Install and Relaunch" while a batch is installing (weakly referenced by Sparkle).
    let delegate = UpdaterDelegate()

    init(bundle: Bundle = .main) {
        let key = bundle.object(forInfoDictionaryKey: "SUPublicEDKey") as? String
        let hasRealKey = !(key ?? "").isEmpty && key != Self.placeholderPublicKey
        // The unit tests' host and Debug UI fixtures never start Sparkle (no update prompts).
        let isFixture = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)["UIFixture"] != nil
        controller = SPUStandardUpdaterController(startingUpdater: hasRealKey && !SettingsStore.isTestHost && !isFixture,
                                                  updaterDelegate: delegate, userDriverDelegate: nil)
    }

    var updater: SPUUpdater { controller.updater }
}

/// Waits for the end of a batch before letting an update relaunch the app (spec §7):
/// a relaunch in the middle would stop the running installs.
final class RelaunchGate {
    private var pending: (() -> Void)?
    var isWaiting: Bool { pending != nil }

    /// Returns true when the relaunch must wait; `relaunch` then runs at `batchEnded()`.
    func shouldPostpone(isBusy: Bool, relaunch: @escaping () -> Void) -> Bool {
        guard isBusy else { return false }
        pending = relaunch
        return true
    }

    func batchEnded() {
        let relaunch = pending
        pending = nil
        relaunch?()
    }
}

final class UpdaterDelegate: NSObject, SPUUpdaterDelegate {
    let gate = RelaunchGate()
    /// Whether a batch is installing now; set by the app once its state exists.
    var isBusy: () -> Bool = { false }

    func updater(_ updater: SPUUpdater, shouldPostponeRelaunchForUpdate item: SUAppcastItem,
                 untilInvokingBlock installHandler: @escaping () -> Void) -> Bool {
        gate.shouldPostpone(isBusy: isBusy(), relaunch: installHandler)
    }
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
