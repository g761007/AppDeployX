# AppDeployX (macOS App)

[![Release](https://img.shields.io/github/v/release/g761007/AppDeployX)](https://github.com/g761007/AppDeployX/releases/latest)
![Platform](https://img.shields.io/badge/macOS-26%2B-blue)
![Swift](https://img.shields.io/badge/Swift-5-orange?logo=swift)
![SwiftUI](https://img.shields.io/badge/UI-SwiftUI-blue?logo=swift)
![devicectl](https://img.shields.io/badge/uses-xcrun%20devicectl-lightgrey)
![Architecture](https://img.shields.io/badge/Arch-Apple%20Silicon%20%7C%20Intel-green)
![Notarized](https://img.shields.io/badge/Developer%20ID-notarized-brightgreen)
[![License](https://img.shields.io/badge/License-MIT-yellow)](LICENSE)

AppDeployX is a fast and lightweight macOS utility that helps iOS developers install `.app` bundles onto real iPhones and iPads over USB or Wi-Fi.  
It puts a clean graphical interface on top of Apple's `xcrun devicectl` (with `ios-deploy` as an optional fallback), offering one-click deployment, clear results, real-time logs, device detection and a recent-apps panel.

**[Download the latest release](https://github.com/g761007/AppDeployX/releases/latest)** · [What's new in 1.1.0](docs/release-notes/1.1.0.md) · [中文介紹](#中文介紹)

<br />

## ⬇️ Download

1. Download `AppDeployX-<version>.zip` and `AppDeployX-<version>.zip.sha256` from [GitHub Releases](https://github.com/g761007/AppDeployX/releases/latest).
2. Optional: check the download. In the folder that holds both files, run:

   ```bash
   shasum -a 256 -c AppDeployX-<version>.zip.sha256
   ```

   It should print `AppDeployX-<version>.zip: OK`.
3. Unzip it and move `AppDeployX.app` to Applications.
4. Open it. The app is signed with Developer ID and notarized by Apple, so it opens like any other downloaded app: macOS only asks once to confirm you want to open an app downloaded from the internet.

The app is a universal build (Apple Silicon and Intel). To build it yourself instead, see **Build from source** below.

---

## 📦 Requirements

| Component | Requirement |
|----------|-------------|
| macOS | 26.0 or later |
| Xcode | Required: provides `xcrun devicectl` and builds the `.app` bundles you install |
| ios-deploy | Optional: only for devices devicectl can't install on (iOS 16 and earlier), USB only |
| Devices | Physical iPhone / iPad over USB or Wi-Fi, paired with this Mac (you tapped **Trust**), with Developer Mode on |
| App bundle | A device build (`.app`) signed with a provisioning profile that includes the device |

### Wi-Fi devices
- A device paired for network use (Xcode > Devices and Simulators > Connect via network) shows up with a **Wi-Fi** tag when it is reachable.
- Before installing, AppDeployX opens the connection (up to 20 seconds). If the device can't be reached you get a clear message: keep it unlocked, awake and on the same network, or use a cable.
- Wi-Fi installs are slower; after 30 seconds the app suggests using USB, and an install stops after 10 minutes.
- `ios-deploy` is USB only: Wi-Fi devices can't be installed through it.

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

### ✔️ One window
- AppDeployX has a single window; closing it quits the app

---

## 🩺 Troubleshooting

When an install fails, the red result says what went wrong and what to do; the full tool output is in the log. The most common cases:

| Message | What to do |
|---------|------------|
| *<device> doesn't trust this Mac* | Unlock the device, tap **Trust** when asked (or pair it in Xcode > Devices and Simulators), then refresh. |
| *Developer Mode is off on <device>* | Turn it on in Settings > Privacy & Security > Developer Mode, restart the device, then try again. |
| *This build's provisioning profile doesn't include <device>* | Add the device to the profile and rebuild, or use a build whose profile includes it. |
| *<device> is locked* | Unlock the device and try again. |
| *The provisioning profile or signing certificate has expired* | Renew the profile or certificate, rebuild, then try again. |
| *Not enough storage on <device>* | Free up space on the device and try again. |
| *<device> was not found* | Check the USB cable and that the device is unlocked, then refresh. |
| *Can't reach <device> over Wi-Fi* | Keep the device unlocked, awake and on the same network as this Mac, or connect it with a USB cable, then refresh. |
| *The Wi-Fi install to <device> timed out* | Keep the device awake and near the router, or use a USB cable. |
| *No install tool found* | Install Xcode (provides devicectl), or run `brew install ios-deploy`. |

If a message isn't recognized, AppDeployX shows the tool's own message; press **Copy** in the log to share the full output.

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

## 🛠️ Build from source

Open `AppDeployX.xcodeproj` in Xcode (with the macOS 26 SDK) and run the `AppDeployX` scheme, or use the command line:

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
docs/release-notes/               // Release notes per version
```

---

## 🧪 Technologies

- SwiftUI, Swift Testing  
- `xcrun devicectl` JSON output, `ios-deploy -j`  
- Process + Pipe with Task cancellation  
- NSWorkspace, UserDefaults  

---

## 📝 Release Notes

- [1.1.0](docs/release-notes/1.1.0.md): devicectl, Wi-Fi devices, clear results, signed and notarized download
- All downloads: [GitHub Releases](https://github.com/g761007/AppDeployX/releases)

### Known limitations (1.1.0)
- No install progress percentage yet (a spinner is shown).
- Not yet tested on a real device: installing on a Wi-Fi device, and installing while the device is locked. Details are in the [1.1.0 release notes](docs/release-notes/1.1.0.md#not-verified-on-a-device).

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

AppDeployX is provided under the MIT license. See [LICENSE](LICENSE) for details.

<br /><br />

# 中文介紹

AppDeployX 是一款專為 iOS 開發者打造的 macOS 工具，  
可透過 USB 或 Wi‑Fi 把 `.app` 安裝到 iPhone／iPad 實機。  
它以簡潔的 GUI 包裝 Apple 的 `xcrun devicectl`（`ios-deploy` 為選用的後備），提供一鍵安裝、清楚的結果、即時 log、裝置偵測與最近使用的 App。

<br />

## ⬇️ 下載

1. 從 [GitHub Releases](https://github.com/g761007/AppDeployX/releases/latest) 下載 `AppDeployX-<版本>.zip` 與 `AppDeployX-<版本>.zip.sha256`。
2. 選用：驗證下載檔。在放這兩個檔案的資料夾執行 `shasum -a 256 -c AppDeployX-<版本>.zip.sha256`，應顯示 `AppDeployX-<版本>.zip: OK`。
3. 解壓後把 `AppDeployX.app` 移到「應用程式」。
4. 直接開啟。App 已用 Developer ID 簽章並經 Apple 公證，開啟方式和一般下載的 App 相同，macOS 只會詢問一次是否要開啟從網路下載的 App。

App 為通用版本（Apple Silicon 與 Intel）。要自行編譯請見下方「從原始碼編譯」。

---

## 📦 系統需求

| 項目 | 需求 |
|------|------|
| macOS | 26.0 以上 |
| Xcode | 必要：提供 `xcrun devicectl`，也用來編譯要安裝的 App |
| ios-deploy | 選用：只有 devicectl 無法安裝的裝置（iOS 16 以下）才需要，只支援 USB |
| iOS 裝置 | 已與此 Mac 配對（已點「信任」）、開啟 Developer Mode，USB 或 Wi‑Fi 連線 |
| App | 實機用的 `.app`，簽章用的描述檔須包含該裝置 |

**Wi‑Fi 裝置**：在 Xcode「Devices and Simulators」勾選透過網路連線後，裝置可連線時會以 Wi‑Fi 標籤出現。安裝前會先連線（最多 20 秒），連不到會顯示說明；Wi‑Fi 安裝較慢，30 秒後會建議改用 USB，10 分鐘後停止。`ios-deploy` 只支援 USB。

---

## 🖥️ 使用方式

1. 開啟 AppDeployX，已連線的裝置會自動列出
2. 把 `.app` 拖到 App Bundle 區，或按「Choose…」
3. 選裝置後按「Install to <裝置>」（或按 Return）
4. 在按鈕下方看結果，在 Log 看細節
5. 按「Cancel Install」可取消
6. 開啟「Launch after install」，安裝成功後會自動啟動 App
7. 用「Recent Apps」切換之前的 `.app`；「Open Build Folder」開啟 DerivedData

---

## 🚀 主要功能

- **自動偵測裝置（USB 與 Wi‑Fi）**：以 `xcrun devicectl` 列出實機，網路配對的 Wi‑Fi 裝置也會列出；每列標示 USB／Wi‑Fi 與使用的工具；未配對、Developer Mode 未開會直接提示；重新整理會保留選取，安裝中不能重新整理。
- **清楚的安裝結果**：主要按鈕「Install to <裝置>」（可按 Return），停用時顯示原因；成功（綠）、失敗（紅，附原因與下一步）、取消（灰）。常見失敗會翻成說明：未信任、Developer Mode 未開、描述檔不含此裝置、裝置鎖定、描述檔過期、空間不足、Wi‑Fi 連不到或逾時。
- **安裝後啟動**（devicectl 裝置）。
- **拖放或按「Choose…」選 `.app`**，顯示圖示、名稱、路徑；「Open Build Folder」開啟 DerivedData。
- **即時 Log**：可選取、可按「Copy」複製，自動捲動與裁切。
- **隨時取消**：取消後顯示「已取消」，不會被當成失敗。
- **最近 5 個 App**，重開後自動載入上次的 `.app`。
- **單一視窗**：關閉視窗即結束 App。

---

## 🩺 疑難排解

安裝失敗時，紅色結果會說明原因與下一步，完整輸出在 Log。常見情況（App 內的訊息為英文）：

- **doesn't trust this Mac**：解鎖裝置並點「信任」（或在 Xcode「Devices and Simulators」配對），再重新整理。
- **Developer Mode is off**：到「設定 > 隱私權與安全性 > 開發者模式」開啟，重新開機後再試。
- **provisioning profile doesn't include**：把裝置加進描述檔後重新編譯，或改用包含此裝置的版本。
- **is locked**：解鎖裝置再試。
- **profile or signing certificate has expired**：更新描述檔或憑證，重新編譯後再試。
- **Not enough storage**：清出裝置空間再試。
- **was not found**：檢查 USB 線並解鎖裝置，再重新整理。
- **Can't reach … over Wi-Fi**／**Wi-Fi install … timed out**：讓裝置保持解鎖、喚醒並與 Mac 在同一網路，或改用 USB 線。
- **No install tool found**：安裝 Xcode（提供 devicectl），或執行 `brew install ios-deploy`。

無法辨識的錯誤會顯示工具原本的訊息；可在 Log 按「Copy」複製完整輸出。

---

## 🔧 選用：`ios-deploy`

```bash
brew install ios-deploy
```

測試時可用 `defaults write com.tw.AppDeployX ForceBackend ios-deploy`（或 `devicectl`）強制使用某個工具，`defaults delete com.tw.AppDeployX ForceBackend` 恢復自動；沒有 UI。

---

## 🛠️ 從原始碼編譯

- 用 Xcode（需 macOS 26 SDK）開啟 `AppDeployX.xcodeproj`，執行 `AppDeployX` scheme。
- 單元測試：`xcodebuild test -project AppDeployX.xcodeproj -scheme AppDeployX -destination 'platform=macOS'`
- 簽章＋公證的 release：`DEVELOPER_ID_APPLICATION=... NOTARY_PROFILE=... scripts/release.sh`，產出在 `dist/`（不進 git）。簽章身分與 notary profile 只從環境變數讀取。

---

## 📝 版本說明

- [1.1.0](docs/release-notes/1.1.0.md)（含中文摘要）；所有下載見 [GitHub Releases](https://github.com/g761007/AppDeployX/releases)。
- 1.1.0 已知限制：還沒有安裝進度百分比（顯示轉圈）；尚未在實機驗證透過 Wi‑Fi 安裝、裝置鎖定時安裝。

---

## ⚠️ 注意事項

- 必須關閉 App Sandbox：需要執行外部工具（`xcrun devicectl`、`ios-deploy`）、讀取任意位置的 `.app`、開啟 DerivedData。
- 不上架 Mac App Store；以 Developer ID 簽章、公證後發佈。

---

## 📄 授權

AppDeployX 使用 MIT License，詳情見 [LICENSE](LICENSE)。

<br/>
