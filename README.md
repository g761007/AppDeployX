# AppDeployX (macOS App)

[![Platform](https://img.shields.io/badge/platform-macOS-blue)]()
[![Swift](https://img.shields.io/badge/Swift-5-orange?logo=swift)]()
[![SwiftUI](https://img.shields.io/badge/SwiftUI-ready-blue?logo=swift)]()
[![devicectl](https://img.shields.io/badge/uses-xcrun%20devicectl-lightgrey)]()
![Architecture](https://img.shields.io/badge/Arch-Intel%20%7C%20Apple%20Silicon-green)
[![License](https://img.shields.io/badge/License-MIT-yellow)]()
![Status](https://img.shields.io/badge/Release-v1.1.0-brightgreen)

AppDeployX is a fast and lightweight macOS utility that helps iOS developers install `.app` bundles onto real iPhones and iPads over USB or Wi-Fi.  
It puts a clean graphical interface on top of Apple's `xcrun devicectl` (with `ios-deploy` as an optional fallback), offering one-click deployment, clear results, real-time logs, device detection and a recent-apps panel.

<br />

## 🚀 Key Features

### ✔️ Automatic device detection (USB and Wi-Fi)
- Lists physical iOS devices with `xcrun devicectl list devices` (JSON output)
- Shows network-paired Wi-Fi devices too; each row is tagged **USB** or **Wi-Fi**, plus the tool used (**devicectl** or **ios-deploy**)
- Warns about devices that can't take installs (not paired, Developer Mode off)
- Keeps your selection when you refresh; Refresh is locked while installing

---

### ✔️ Clear install results
- Prominent **Install to <device>** button (Return key), with the reason shown when it's disabled
- Result below the button: green (installed), red (failed, with the cause and the next step), grey (cancelled)
- Common failures are explained: device not trusted, Developer Mode off, device missing from the provisioning profile, device locked, expired profile, not enough storage, Wi-Fi unreachable or timed out
- Optional **Launch after install** (devicectl devices)

---

### ✔️ Choose or drop `.app` bundles
- Drop an `.app` into the App Bundle area, or press **Choose…**
- Shows the app icon, name and full path
- “Open Build Folder” opens Xcode DerivedData to locate build outputs

---

### ✔️ Real-time log viewer
- Live output from devicectl / ios-deploy, auto-scrolls to the bottom
- Selectable text and a **Copy** button
- Background buffering and auto-trimming keep the UI smooth

---

### ✔️ Cancel installation anytime
- **Cancel Install** stops the running tool; the result shows as cancelled, not failed

---

### ✔️ Recent Apps (up to 5)
- Remembers the last five `.app` bundles and restores the most recent one on launch

---

## 📦 Requirements

| Component | Requirement |
|----------|-------------|
| macOS | 26.0 or later |
| Xcode | Required: provides `xcrun devicectl` and builds the `.app` bundles you install |
| ios-deploy | Optional: only for devices devicectl can't install on (iOS 16 and earlier) |
| Devices | Physical iPhone / iPad, paired with this Mac, over USB or Wi-Fi, with Developer Mode on |

### Wi-Fi devices
- A device paired for network use (Xcode > Devices and Simulators > Connect via network) shows up with a **Wi-Fi** tag when it is reachable.
- Before installing, AppDeployX opens the connection (up to 20 seconds). If the device can't be reached you get a clear message: keep it unlocked, awake and on the same network, or use a cable.
- Wi-Fi installs are slower; after 30 seconds the app suggests using USB, and an install stops after 10 minutes.
- `ios-deploy` is USB only: Wi-Fi devices can't be installed through it.

---

## ⬇️ Getting AppDeployX

- **Release zip:** a Developer ID signed and notarized `AppDeployX-<version>.zip`. Unzip it and move `AppDeployX.app` to Applications. Check the download against the `.sha256` file next to it: `shasum -a 256 -c AppDeployX-<version>.zip.sha256`.
- **From source:** open `AppDeployX.xcodeproj` in Xcode and run the `AppDeployX` scheme.

---

## 🔧 Optional: `ios-deploy`

devicectl handles iOS 17 and later. For older devices AppDeployX falls back to `ios-deploy` when it is installed:

```bash
brew install ios-deploy
```

AppDeployX looks for it at `/opt/homebrew/bin/ios-deploy` (Apple Silicon) and `/usr/local/bin/ios-deploy` (Intel).

### Forcing a backend (testing)

There is no UI for this; use `defaults`:

```bash
defaults write com.tw.AppDeployX ForceBackend ios-deploy   # or: devicectl
defaults delete com.tw.AppDeployX ForceBackend             # back to automatic
```

Press **Refresh** afterwards.

---

## 🖥️ How to Use

1. Launch AppDeployX — connected devices appear automatically  
2. Drop an `.app` bundle into the App Bundle area, or press **Choose…**  
3. Select a device and press **Install to <device>** (or Return)  
4. Watch the result below the button and the details in the log  
5. Press **Cancel Install** to stop  
6. Turn on **Launch after install** to open the app when the install succeeds  
7. Use **Recent Apps** to switch between previous bundles; **Open Build Folder** opens DerivedData  

---

## 🛠️ Development

```bash
# Build
xcodebuild -project AppDeployX.xcodeproj -scheme AppDeployX -configuration Debug build

# Unit tests (Swift Testing; no device needed)
xcodebuild test -project AppDeployX.xcodeproj -scheme AppDeployX -destination 'platform=macOS'
```

### Release (signed and notarized)

```bash
DEVELOPER_ID_APPLICATION="<identity name or SHA-1>" NOTARY_PROFILE="<notarytool profile>" scripts/release.sh
```

The script archives a Release build, signs it with Developer ID and the hardened runtime, notarizes it with `notarytool`, staples the ticket, zips it with `ditto` and writes a SHA-256 file to `dist/` (gitignored). The identity and notary profile come only from environment variables. Verify a build with:

```bash
codesign --verify --deep --strict --verbose=2 AppDeployX.app
spctl -a -vv -t exec AppDeployX.app      # expect: source=Notarized Developer ID
xcrun stapler validate AppDeployX.app
```

---

## 🧩 Project Structure

```
AppDeployX/Sources/
 ├─ AppDeployX.swift              // App entry point: single window, quits when closed
 ├─ AppState.swift                // Refresh, install/cancel/launch, logging, persistence
 ├─ ContentView.swift             // Main layout, DeviceRow, InstallStatusView
 ├─ Model/                        // Device, InstallPhase (state machine), InstallGate, AppBundleInfo
 ├─ Backend/                      // DeviceBackend, DevicectlBackend, IOSDeployBackend,
 │                                // BackendSelector, ProcessRunner
 └─ Errors/                       // DeployError, ErrorTranslator
AppDeployXTests/                  // Unit tests and de-identified fixtures
scripts/release.sh                // Signed + notarized release
```

---

## 🧪 Technologies

- SwiftUI, Swift Testing  
- `xcrun devicectl` JSON output, `ios-deploy -j`  
- Process + Pipe with Task cancellation  
- NSWorkspace, UserDefaults  

---

## 🙏 Acknowledgements

### **ios-deploy**  
https://github.com/ios-control/ios-deploy  
AppDeployX started on top of `ios-deploy` and still uses it as a fallback for older devices. Thanks to its maintainers and contributors.

---

## ⚠️ Notes

### Disable App Sandbox
AppDeployX must run without the sandbox because it needs to:
- Run external tools (`xcrun devicectl`, `ios-deploy`)  
- Read `.app` bundles from anywhere on disk  
- Open DerivedData and read app icons  

### Not intended for Mac App Store distribution
This is a developer tool, distributed as a Developer ID signed and notarized app.

---

## 📄 License

AppDeployX is provided under the MIT license. See LICENSE file for details.

<br /><br />

# 中文介紹

AppDeployX 是一款專為 iOS 開發者打造的 macOS 工具，  
可透過 USB 或 Wi‑Fi 把 `.app` 安裝到 iPhone／iPad 實機。  
它以簡潔的 GUI 包裝 Apple 的 `xcrun devicectl`（`ios-deploy` 為選用的後備），提供一鍵安裝、清楚的結果、即時 log、裝置偵測與最近使用的 App。

<br />

## 🚀 主要功能

- **自動偵測裝置（USB 與 Wi‑Fi）**：以 `xcrun devicectl` 列出實機，網路配對的 Wi‑Fi 裝置也會列出；每列標示 USB／Wi‑Fi 與使用的工具；未配對、Developer Mode 未開會直接提示；重新整理會保留選取，安裝中不能重新整理。
- **清楚的安裝結果**：主要按鈕「Install to <裝置>」（可按 Return），停用時顯示原因；成功（綠）、失敗（紅，附原因與下一步）、取消（灰）。常見失敗會翻成說明：未信任、Developer Mode 未開、描述檔不含此裝置、裝置鎖定、描述檔過期、空間不足、Wi‑Fi 連不到或逾時。
- **安裝後啟動**（devicectl 裝置）。
- **拖放或按「Choose…」選 `.app`**，顯示圖示、名稱、路徑；「Open Build Folder」開啟 DerivedData。
- **即時 Log**：可選取、可按「Copy」複製，自動捲動與裁切。
- **隨時取消**：取消後顯示「已取消」，不會被當成失敗。
- **最近 5 個 App**，重開後自動載入上次的 `.app`。

---

## 📦 系統需求

| 項目 | 需求 |
|------|------|
| macOS | 26.0 以上 |
| Xcode | 必要：提供 `xcrun devicectl`，也用來編譯要安裝的 App |
| ios-deploy | 選用：只有 devicectl 無法安裝的裝置（iOS 16 以下）才需要 |
| iOS 裝置 | 已與此 Mac 配對、開啟 Developer Mode，USB 或 Wi‑Fi 連線 |

**Wi‑Fi 裝置**：在 Xcode「Devices and Simulators」勾選透過網路連線後，裝置可連線時會以 Wi‑Fi 標籤出現。安裝前會先連線（最多 20 秒），連不到會顯示說明；Wi‑Fi 安裝較慢，30 秒後會建議改用 USB，10 分鐘後停止。`ios-deploy` 只支援 USB。

---

## ⬇️ 取得方式

- **Release zip**：已用 Developer ID 簽章並經 Apple 公證的 `AppDeployX-<版本>.zip`，解壓後把 `AppDeployX.app` 移到「應用程式」。可用旁邊的 `.sha256` 檔驗證：`shasum -a 256 -c AppDeployX-<版本>.zip.sha256`。
- **從原始碼**：用 Xcode 開啟 `AppDeployX.xcodeproj`，執行 `AppDeployX` scheme。

---

## 🔧 選用：`ios-deploy`

```bash
brew install ios-deploy
```

測試時可用 `defaults write com.tw.AppDeployX ForceBackend ios-deploy`（或 `devicectl`）強制使用某個工具，`defaults delete com.tw.AppDeployX ForceBackend` 恢復自動；沒有 UI。

---

## 🛠️ 開發

- 單元測試：`xcodebuild test -project AppDeployX.xcodeproj -scheme AppDeployX -destination 'platform=macOS'`
- 簽章＋公證的 release：`DEVELOPER_ID_APPLICATION=... NOTARY_PROFILE=... scripts/release.sh`，產出在 `dist/`（不進 git）。簽章身分與 notary profile 只從環境變數讀取。

---

## ⚠️ 注意事項

- 必須關閉 App Sandbox：需要執行外部工具（`xcrun devicectl`、`ios-deploy`）、讀取任意位置的 `.app`、開啟 DerivedData。
- 不上架 Mac App Store；以 Developer ID 簽章、公證後發佈。

---

## 📄 授權

AppDeployX 使用 MIT License，詳情見 LICENSE。

<br/>
