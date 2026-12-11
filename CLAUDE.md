# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

AppDeployX is a macOS SwiftUI utility that installs `.app` bundles onto physical iOS devices over USB or Wi-Fi. It drives Apple's `xcrun devicectl` (primary, ships with Xcode) and falls back to `ios-deploy` (optional, `brew install ios-deploy`, USB only) for devices devicectl can't install on. One app target, one unit test target (`AppDeployXTests`, Swift Testing), no external Swift packages.

## Build & Test

```bash
# Debug build
xcodebuild -project AppDeployX.xcodeproj -scheme AppDeployX -configuration Debug build

# Unit tests (no device needed; all tool output comes from fixtures)
xcodebuild test -project AppDeployX.xcodeproj -scheme AppDeployX -destination 'platform=macOS'

# Signed + notarized release zip into dist/ (identity and profile only via env vars)
DEVELOPER_ID_APPLICATION=... NOTARY_PROFILE=... scripts/release.sh
```

The shared scheme is committed (`xcshareddata/xcschemes/AppDeployX.xcscheme`). There is no lint configuration. Verifying real installs needs a paired iPhone/iPad; never put device UDIDs in commits or fixtures (fixtures are de-identified).

## Project settings that matter

- `ENABLE_APP_SANDBOX = NO` is required: the app spawns `xcrun devicectl` and `ios-deploy`, reads arbitrary `.app` bundles, and opens DerivedData. Do not enable the sandbox. Hardened runtime is on; no entitlements are needed for spawning child processes.
- `MACOSX_DEPLOYMENT_TARGET = 26.0`, `SWIFT_VERSION = 5.0`, `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` (mark pure types `nonisolated` so tests and background work can use them).
- `AppDeployX/` and `AppDeployXTests/` are `PBXFileSystemSynchronizedRootGroup`s: new files are picked up without editing `project.pbxproj`. Files in `AppDeployXTests/Fixtures/` are bundled as test resources (load them with `Fixture`).
- Version: `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION` in the pbxproj (1.1.0 / 2).

## Architecture

`AppDeployX/Sources/`:

- `AppDeployX.swift` — single `Window` scene (no File > New Window); `AppDelegate` quits when the last window closes.
- `AppState.swift` (`ObservableObject`, main actor) — refresh, install/cancel/launch, log buffering, persistence. Created as a `@StateObject` and injected via `.environmentObject`.
- `ContentView.swift` — UI only: `ContentView`, `DeviceRow`, `InstallStatusView`, `Tag`.
- `Model/` — `Device` (`id` is the UDID; `connection` USB/Wi-Fi; `backend`), `InstallPhase` (pure reducer), `InstallGate` (disabled reasons, selection keeping), `AppBundleInfo` (bundle id from the iOS app's root `Info.plist`).
- `Backend/` — `DeviceBackend` protocol; `DevicectlBackend`; `IOSDeployBackend`; `BackendSelector` (pure); `ProcessRunner`.
- `Errors/` — `DeployError` (kind, title, recovery, raw) and `ErrorTranslator` (rules tagged verified / binary / GUESSED).

Key flows:

- **Processes** — every tool call goes through `ProcessRunner.run`, which streams output and terminates the process when the calling `Task` is cancelled. Cancel = `installTask.cancel()`.
- **devicectl** — always `--json-output <temp file>`; never parse its terminal text. Only the non-deprecated `properties` object is read. Listed: physical iOS devices that are `connected` (wired or `localNetwork`) or `disconnected` + `localNetwork` with the `connectdevice` capability (Wi-Fi on demand). On-demand Wi-Fi devices get a `device info details --timeout 20` pre-connect that must report the `installapp` capability; Wi-Fi installs use `--timeout 600`. devicectl's minimum `--timeout` is 5.
- **ios-deploy** — `-c -j -t 3` (concatenated JSON objects, USB only) and `--id <udid> --bundle <path> --no-wifi`. No launch support.
- **Backend choice** — `BackendSelector.merge`: devicectl when it can install and iOS ≥ 17; otherwise ios-deploy if it sees the device; ios-deploy-only devices are added; output is sorted USB first. Hidden override: `defaults write com.tw.AppDeployX ForceBackend ios-deploy|devicectl` (Wi-Fi devices stay listed but blocked under ios-deploy).
- **State** — `InstallPhase.reduce` drives the UI; once the user cancels (`didCancel`), the end state is always `.cancelled`. A launch failure keeps the install `.succeeded` with `launch: .failed`.
- **Logging** — `appendLog` buffers on a private serial `logQueue`; a 0.1 s delayed flush moves text to `@Published logText` (trimmed to 20,000 chars). Background code logs through `AppState.logSink`, never by mutating `logText`.
- **Persistence** — `UserDefaults`: last app URL, up to 5 recent apps, `LaunchAfterInstall`, optional `ForceBackend`.
