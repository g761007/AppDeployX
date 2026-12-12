# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

AppDeployX is a macOS SwiftUI utility that installs `.app` bundles onto one or several physical iOS devices at once over USB or Wi-Fi. It drives Apple's `xcrun devicectl` (primary, ships with Xcode) and falls back to `ios-deploy` (optional, `brew install ios-deploy`, USB only) for devices devicectl can't install on. One app target, one unit test target (`AppDeployXTests`, Swift Testing). The only Swift package is Sparkle (in-app updates), pinned to an exact version; `Package.resolved` is committed.

## Build & Test

```bash
# Debug build
xcodebuild -project AppDeployX.xcodeproj -scheme AppDeployX -configuration Debug build

# Unit tests (no device needed; all tool output comes from fixtures)
xcodebuild test -project AppDeployX.xcodeproj -scheme AppDeployX -destination 'platform=macOS'

# Signed + notarized release zip into dist/ (identity and profile only via env vars)
DEVELOPER_ID_APPLICATION=... NOTARY_PROFILE=... scripts/release.sh

# After the GitHub release is live: appcast item + cask update in local checkouts (never pushes)
scripts/prepare-update.sh dist/AppDeployX-<version>.zip <gh-pages checkout> <tap checkout>
```

Full release process, Sparkle keys and approvals: `docs/releasing.md`.

The shared scheme is committed (`xcshareddata/xcschemes/AppDeployX.xcscheme`). There is no lint configuration. Verifying real installs needs a paired iPhone/iPad; never put device UDIDs in commits or fixtures (fixtures are de-identified).

## Project settings that matter

- `ENABLE_APP_SANDBOX = NO` is required: the app spawns `xcrun devicectl` and `ios-deploy`, reads arbitrary `.app` bundles, and opens DerivedData. Do not enable the sandbox. Hardened runtime is on; no entitlements are needed for spawning child processes.
- `MACOSX_DEPLOYMENT_TARGET = 26.0`, `SWIFT_VERSION = 5.0`, `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` (mark pure types `nonisolated` so tests and background work can use them).
- `AppDeployX/` and `AppDeployXTests/` are `PBXFileSystemSynchronizedRootGroup`s: new files are picked up without editing `project.pbxproj`. Files in `AppDeployXTests/Fixtures/` are bundled as test resources (load them with `Fixture`).
- Version: `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION` in the pbxproj (1.2.0 / 3). `CURRENT_PROJECT_VERSION` is Sparkle's version: a whole number that must grow every release.
- `INFOPLIST_FILE = Config/AppDeployX-Info.plist` is merged into the generated Info.plist (`GENERATE_INFOPLIST_FILE` stays on). It holds `SUFeedURL` and `SUPublicEDKey`; it must stay outside the synchronized `AppDeployX/` group, or it is copied as a resource too. `SUPublicEDKey` holds the owner's real Sparkle public key (it must match `generate_keys -p`, which `scripts/release.sh` checks). If it is ever reset to the placeholder `REPLACE_WITH_SPARKLE_PUBLIC_ED_KEY`, the updater is not started and `scripts/release.sh` refuses to run.
- Sparkle EdDSA private key: owner's login keychain only. Never run `generate_keys` (except the owner), never read, export or store the private key anywhere.

## Architecture

`AppDeployX/Sources/`:

- `AppDeployX.swift` — single `Window` scene (no File > New Window); `AppDelegate` quits when the last window closes.
- `AppState.swift` (`ObservableObject`, main actor) — stored state, refresh, log buffering, persistence; behaviour split into `AppState+Batch.swift` (install/cancel/retry/launch, preflight, notification), `AppState+Groups.swift`, `AppState+Builds.swift`. Created as a `@StateObject` and injected via `.environmentObject`. No nested `ObservableObject`s.
- `BatchEngine.swift` (main actor) — runs a batch: one `Task` per device, `AsyncLimiter` slots, serial lanes, cancel one/all, rerun, launch; publishes `BatchRun` to `AppState` via `onChange`.
- `ContentView.swift` — `NavigationSplitView` layout, `InstallStatusView`, `Tag`. `Views/` — `SidebarView` (groups, `DeviceRow` checkboxes), `AppCardView`, `BatchResultView`, `RecentBuildsView`, `NewBuildBanner`, `LogDrawer`.
- `Model/` — `Device` (`id` is the UDID; `connection` USB/Wi-Fi; `backend`; `kind` iPhone/iPad), `InstallPhase` (pure reducer, one per device), `BatchModels` (`JobState`, `DeviceJob`, `BatchRun`, `BatchSummary` with merged errors), `BatchPlanner`, `Preflight`, `InstallGate` (device block reasons), `DeviceGroup`/`GroupRules`, `LastBatch`, `LogLine`, `ProvisioningProfile`, `AppBundleInfo` (root `Info.plist`; build time = `_CodeSignature/CodeResources` mtime).
- `Builds/` — `BuildScanner` (fixed-depth DerivedData scan, top 10), `BuildWatcher` (FSEvents), `NewBuildRule`.
- `Backend/` — `DeviceBackend` protocol; `DevicectlBackend`; `IOSDeployBackend`; `BackendSelector` (pure); `ProcessRunner`; `AsyncLimiter` (actor); `ProfileReader` (`security cms -D`).
- `Errors/` — `DeployError` (kind, title, recovery, raw) and `ErrorTranslator` (rules tagged verified / binary / GUESSED).
- `Updates/Updater.swift` — `AppUpdater` (owns `SPUStandardUpdaterController`, started only with a real public key) and the `CheckForUpdatesView` menu item, added in `AppDeployX.swift` with `CommandGroup(after: .appInfo)`. Keep Sparkle code out of the views.

Key flows:

- **Processes** — every tool call goes through `ProcessRunner.run`, which streams output and terminates the process when the calling `Task` is cancelled. Cancelling a device = cancelling its job `Task` in `BatchEngine`.
- **Batch** — `BatchPlanner.plan` turns checked devices into `.queued` or `.skipped(reason, canOverride)` jobs: `InstallGate.deviceBlockReason` (not overridable) then `Preflight` (min iOS, device family, profile devices/expiry; overridable with "Install anyway"). `BatchEngine` runs queued jobs, at most `MaxConcurrentInstalls` (default 3, from the spike in the v1.2 plan) at once; ios-deploy devices and Wi-Fi devices each run one at a time. Refresh stays locked during a batch; checks may change and apply to the next batch.
- **Groups / recent builds** — a group remembers the bundle ids it installed (one group per bundle id); choosing an app checks that group's connected members, else the app's last targets. `BuildScanner` lists `<root>/*/Build/Products/*-iphoneos/*.app`, skipping builds touched in the last 3 s; FSEvents triggers a rescan. The new-build banner only shows for the chosen app's bundle id. **Never install automatically.**
- **devicectl** — always `--json-output <temp file>`; never parse its terminal text. Only the non-deprecated `properties` object is read. Listed: physical iOS devices that are `connected` (wired or `localNetwork`) or `disconnected` + `localNetwork` with the `connectdevice` capability (Wi-Fi on demand). On-demand Wi-Fi devices get a `device info details --timeout 20` pre-connect that must report the `installapp` capability; Wi-Fi installs use `--timeout 600`. devicectl's minimum `--timeout` is 5.
- **ios-deploy** — `-c -j -t 3` (concatenated JSON objects, USB only) and `--id <udid> --bundle <path> --no-wifi`. No launch support.
- **Backend choice** — `BackendSelector.merge`: devicectl when it can install and iOS ≥ 17; otherwise ios-deploy if it sees the device; ios-deploy-only devices are added; output is sorted USB first. Hidden override: `defaults write com.tw.AppDeployX ForceBackend ios-deploy|devicectl` (Wi-Fi devices stay listed but blocked under ios-deploy).
- **State** — `InstallPhase.reduce` drives each device's row; once the user cancels a job (`didCancel`), its end state is always `.cancelled`. A launch failure keeps the install `.succeeded` with `launch: .failed`.
- **Logging** — `appendLog(_:device:)` buffers `LogLine`s on a private serial `logQueue`; a 0.1 s delayed flush moves them to `@Published logLines` (last 2,000 lines). Device lines are prefixed `[name] ` and filterable. Background code logs through `AppState.logSink` / `logSink(for:)`, never by mutating `logLines`.
- **Updates** — Sparkle with its defaults: asks about automatic checks on the second launch, never installs silently (no `SUEnableAutomaticChecks`, no `SUAutomaticallyUpdate`). Feed: `gh-pages` appcast via GitHub Pages. `scripts/release.sh` signs Sparkle inside-out (Installer.xpc, Downloader.xpc with `--preserve-metadata=entitlements`, Autoupdate, Updater.app, the framework, then the app; never `--deep`). The Homebrew cask (`packaging/homebrew/`, published in the owner's tap) uses `auto_updates true`.
- **Persistence** — `UserDefaults`: last app URL, up to 5 recent apps, `LaunchAfterInstall`, `CheckedDeviceIDs`, `LastBatch`, `DeviceGroups`, `LastTargetsByBundleID`, `BuildSearchFolders`, optional `ForceBackend` and `MaxConcurrentInstalls`. UDIDs live only there, never in summaries, fixtures or commits.
