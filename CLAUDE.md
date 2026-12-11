# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

AppDeployX is a macOS SwiftUI utility that installs `.app` bundles onto USB-connected physical iOS devices by wrapping the `ios-deploy` CLI (`brew install ios-deploy`). Single Xcode target, no external Swift packages, no test target.

## Build & Run

```bash
# Debug build
xcodebuild -project AppDeployX.xcodeproj -scheme AppDeployX -configuration Debug build

# Release build
xcodebuild -project AppDeployX.xcodeproj -scheme AppDeployX -configuration Release build
```

There are no tests or lint configuration. Verifying device listing/installation requires a real iPhone/iPad connected via USB and `ios-deploy` installed.

## Project settings that matter

- `ENABLE_APP_SANDBOX = NO` is required: the app spawns `ios-deploy`, reads arbitrary `.app` bundles, and opens DerivedData. Do not enable the sandbox.
- `MACOSX_DEPLOYMENT_TARGET = 26.0` in the pbxproj.
- The `AppDeployX/` folder is a `PBXFileSystemSynchronizedRootGroup`: new Swift files dropped into `AppDeployX/Sources/` are picked up automatically without editing `project.pbxproj`.

## Architecture

Nearly all code lives in `AppDeployX/Sources/ContentView.swift`, despite the name. It contains:

- `Device` — model (`id` is the UDID passed to `ios-deploy --id`).
- `AppState` (`ObservableObject`) — all logic: device refresh, install/cancel, log buffering, persistence. Created as a `@StateObject` in `AppDeployX.swift` and injected via `.environmentObject`.
- `ContentView` and `DeviceRow` — UI only; they call into `AppState`.

Key flows inside `AppState`:

- **ios-deploy invocation** — every call goes through `makeIOSDeployProcess(_:)`, which resolves the binary from a hard-coded list (`/opt/homebrew/bin/ios-deploy`, `/usr/local/bin/ios-deploy`) and wires stdout/stderr to a `Pipe`. Device listing runs `-c`; install runs `--id <udid> --bundle <path>`. Cancellation calls `terminate()` on the stored `currentInstallProcess`.
- **Device parsing** — `refreshDevices()` uses `parseDevicesFromIOSDeploy(_:)`, which splits `ios-deploy -c` output lines by position. A second parser, `parseDevices(from:)`, exists but is not the active path.
- **Logging** — `appendLog` writes into a pending buffer on a private serial `logQueue`; a 0.1s-delayed flush moves it to the `@Published logText` on the main thread, which is trimmed to `maxLogLength` (20,000 chars). Process output should go through `appendLog`, not mutate `logText` directly, to keep the UI responsive.
- **Persistence** — `UserDefaults` stores the last selected app URL (restored on launch via the `appURL` didSet/load) and up to 5 recent app URLs.
