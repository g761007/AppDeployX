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
Build once in Xcode, check your test devices, and install to all of them with one click. It puts a clean graphical interface on top of Apple's `xcrun devicectl` (with `ios-deploy` as an optional fallback), offering batch installs, device groups, a list of your recent Xcode builds, clear per-device results and real-time logs.

**[Download the latest release](https://github.com/g761007/AppDeployX/releases/latest)** · [What's new in 1.2.0](docs/release-notes/1.2.0.md) · [中文介紹](#中文介紹)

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

### Homebrew and automatic updates (from the next release)

These start with the first release after 1.2.0; until it is out, use the download above.

- **Homebrew:**

  ```bash
  brew install --cask g761007/tap/appdeployx
  ```

  Naming the cask in full (`g761007/tap/appdeployx`) tells Homebrew to trust this one cask from the tap. Remove it with `brew uninstall --cask appdeployx` (add `--zap` to also delete its settings).
- **Updates inside the app:** choose **AppDeployX ▸ Check for Updates…**. On its second launch the app asks whether it may check for updates automatically; it never installs an update without asking. Updates are signed (Sparkle EdDSA) and the app is notarized like the zip.
- **Coming from 1.2.0 or earlier:** those versions cannot update themselves. Install the new version once by hand (download above, replace the app in Applications) or with Homebrew; your settings are kept. Later versions arrive through **Check for Updates…**.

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

1. Launch AppDeployX — connected devices appear in the sidebar automatically  
2. Click a build under **Recent Xcode Builds**, drop an `.app` bundle into the App Bundle area, or press **Choose…**  
3. Check the devices to install to (or click a group) and press **Install to N devices** (or Return)  
4. Watch each device's result below; open the log drawer (⇧⌘L) for details  
5. Press **Cancel** on a row, or **Cancel All** (⌘.) to stop  
6. Turn on **Launch after install** to open the app when the install succeeds  
7. After rebuilding in Xcode, press **Install Again** (⌘R), or **Install to Last Batch** in the new-build banner  

---

## 🚀 Key Features

### ✔️ Install to several devices at once
- Check devices in the sidebar; each one installs on its own Task, up to 3 at a time (`ios-deploy` and Wi-Fi devices one at a time)
- A device that isn't ready is skipped, not a blocker for the rest of the batch
- Cancel one device or the whole batch; a cancelled install shows as cancelled, not failed
- **Install Again** (⌘R) repeats the last batch with the newest build of its app

---

### ✔️ Clear per-device results
- Prominent **Install to N devices** button (Return key), with the reason shown when it's disabled
- One row per device: installed, failed (with the cause), skipped (with the reason) or cancelled, plus a summary line such as "2/3 installed · 0:05"
- The same error on several devices is explained once, with the next step
- **Retry Failed**, **Retry** per device, **Launch All** and **Copy Summary** (device names only, no identifiers)
- Common failures are explained: device not trusted, Developer Mode off, device missing from the provisioning profile, device locked, expired profile, not enough storage, Wi-Fi unreachable or timed out
- Optional **Launch after install** (devicectl devices)
- A notification when a batch finishes while you are in another app

---

### ✔️ Checks before installing
- iOS older than the app's `MinimumOSVersion`, an iPhone-only app on an iPad (or the reverse), a device missing from the app's provisioning profile, or an expired profile is flagged under the device and that device is skipped
- **Install anyway** overrides a check for one device

---

### ✔️ Device groups
- Save the checked devices as a named group (**+** next to Groups); right-click to update, rename or delete
- Install an app with a group once, and choosing that app later checks the group's connected members again (remembered per bundle id)
- Members that are not connected are listed by their last known name

---

### ✔️ Recent Xcode builds
- Lists the 10 newest device builds (`*-iphoneos/*.app`) in DerivedData across all projects: name, version, configuration, project and build time
- Click one to choose it; add other folders with **Add Search Folder…**
- When Xcode finishes a newer build of the chosen app, a banner offers to install it to the last batch. Nothing is installed automatically.

---

### ✔️ Automatic device detection (USB and Wi-Fi)
- Lists physical iOS devices with `xcrun devicectl list devices` (JSON output)
- Shows network-paired Wi-Fi devices too; each row is tagged **USB** or **Wi-Fi**, plus the tool used (**devicectl** or **ios-deploy**)
- Warns about devices that can't take installs (not paired, Developer Mode off)
- Keeps your checked devices when you refresh; Refresh is locked while installing

---

### ✔️ Choose or drop `.app` bundles
- Drop an `.app` into the App Bundle area, or press **Choose…**
- Shows the app icon, name, version, bundle id, build time and full path
- “Open Build Folder” opens Xcode DerivedData to locate build outputs

---

### ✔️ Real-time log viewer
- Live output from devicectl / ios-deploy in a drawer at the bottom (⇧⌘L), auto-scrolls to the bottom
- Each line about a device starts with its name; show all devices or one
- Selectable text and a **Copy** button
- Background buffering and auto-trimming keep the UI smooth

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

Devices can also be skipped before the install starts; the reason is shown under the device:

| Message | What to do |
|---------|------------|
| *Needs iOS X; <device> has iOS Y* | Update the device, or lower the deployment target and rebuild. |
| *This app supports iPhone only; <device> is an iPad* | Add the device family in Xcode (Supported Destinations) and rebuild. |
| *<device> is not in the app's provisioning profile* | Register the device in your Apple Developer account (Xcode can do it), then build again. |
| *The app's provisioning profile expired* | Build the app again in Xcode. |

If a check is wrong, tick **Install anyway** under the device.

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

### Concurrent installs

Up to 3 devices install at the same time. To change it:

```bash
defaults write com.tw.AppDeployX MaxConcurrentInstalls 2   # 1 = one after the other
defaults delete com.tw.AppDeployX MaxConcurrentInstalls    # back to 3
```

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

The app embeds Sparkle, so the script signs Sparkle's nested parts inside-out before the app, and it refuses to run until the Sparkle public key replaces the placeholder in `Config/AppDeployX-Info.plist`. Key setup, the appcast, the Homebrew cask and the full release order are in [docs/releasing.md](docs/releasing.md).

---

## 🧩 Project Structure

```
AppDeployX/Sources/
 ├─ AppDeployX.swift              // App entry point: single window, quits when closed
 ├─ AppState*.swift               // Refresh, batch, groups, builds, logging, persistence
 ├─ BatchEngine.swift             // Runs a batch: concurrency limit, cancel, retry, launch
 ├─ ContentView.swift             // Split view layout, InstallStatusView
 ├─ Views/                        // Sidebar, app card, batch results, recent builds, log drawer
 ├─ Model/                        // Device, InstallPhase, batch models and planner, Preflight,
 │                                // DeviceGroup, LastBatch, ProvisioningProfile, AppBundleInfo
 ├─ Builds/                       // BuildScanner (DerivedData), BuildWatcher (FSEvents), NewBuildRule
 ├─ Backend/                      // DeviceBackend, DevicectlBackend, IOSDeployBackend,
 │                                // BackendSelector, ProcessRunner, AsyncLimiter, ProfileReader
 ├─ Errors/                       // DeployError, ErrorTranslator
 └─ Updates/                      // Sparkle updater and the Check for Updates… command
AppDeployXTests/                  // Unit tests and de-identified fixtures
Config/AppDeployX-Info.plist      // Sparkle keys merged into the generated Info.plist
scripts/release.sh                // Signed + notarized release
scripts/prepare-update.sh         // Appcast item + cask update for a published release
packaging/homebrew/               // Cask template for the g761007/homebrew-tap repository
docs/releasing.md                 // Release process, Sparkle keys, appcast, Homebrew
docs/release-notes/               // Release notes per version
```

---

## 🧪 Technologies

- SwiftUI, Swift Testing  
- Sparkle 2 (in-app updates, the only package dependency)  
- `xcrun devicectl` JSON output, `ios-deploy -j`  
- Process + Pipe with Task cancellation  
- Swift concurrency (one Task per device, actor-based limiter)  
- FSEvents, NSWorkspace, UserNotifications, UserDefaults  

---

## 📝 Release Notes

- [1.2.0](docs/release-notes/1.2.0.md): install to several devices at once, device groups, recent Xcode builds, checks before installing
- [1.1.0](docs/release-notes/1.1.0.md): devicectl, Wi-Fi devices, clear results, signed and notarized download
- All downloads: [GitHub Releases](https://github.com/g761007/AppDeployX/releases)

### Known limitations (1.2.0)
- No install progress percentage yet (a spinner is shown).
- Not yet tested on a real device: three or more devices at once, installing on a Wi-Fi device, and installing while the device is locked. Details are in the [1.2.0 release notes](docs/release-notes/1.2.0.md#not-verified-on-a-device).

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
Xcode build 一次、勾好測試機，按一下就全部裝好。它以簡潔的 GUI 包裝 Apple 的 `xcrun devicectl`（`ios-deploy` 為選用的後備），提供多支同時安裝、裝置群組、最近的 Xcode build 清單、每支裝置的清楚結果與即時 log。

<br />

## ⬇️ 下載

1. 從 [GitHub Releases](https://github.com/g761007/AppDeployX/releases/latest) 下載 `AppDeployX-<版本>.zip` 與 `AppDeployX-<版本>.zip.sha256`。
2. 選用：驗證下載檔。在放這兩個檔案的資料夾執行 `shasum -a 256 -c AppDeployX-<版本>.zip.sha256`，應顯示 `AppDeployX-<版本>.zip: OK`。
3. 解壓後把 `AppDeployX.app` 移到「應用程式」。
4. 直接開啟。App 已用 Developer ID 簽章並經 Apple 公證，開啟方式和一般下載的 App 相同，macOS 只會詢問一次是否要開啟從網路下載的 App。

App 為通用版本（Apple Silicon 與 Intel）。要自行編譯請見下方「從原始碼編譯」。

### Homebrew 與自動更新（下一版起）

以下從 1.2.0 之後的第一個版本開始提供；在那之前請用上面的下載方式。

- **Homebrew：** `brew install --cask g761007/tap/appdeployx`。寫出完整名稱，Homebrew 只會信任這一個 cask。移除用 `brew uninstall --cask appdeployx`（加 `--zap` 會一併刪除設定）。
- **App 內更新：** 選單 **AppDeployX ▸ Check for Updates…**。第二次啟動時會詢問是否自動檢查更新；不會未經詢問就安裝。更新檔有 Sparkle EdDSA 簽章，App 本身同樣經過公證。
- **從 1.2.0 或更早版本升級：** 舊版沒有自動更新功能，請手動安裝一次新版（下載後取代「應用程式」裡的 App）或改用 Homebrew，設定會保留。之後的版本就能用 **Check for Updates…** 更新。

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

1. 開啟 AppDeployX，已連線的裝置會自動列在側欄
2. 在「Recent Xcode Builds」點一個 build，或把 `.app` 拖到 App Bundle 區、按「Choose…」
3. 勾選要安裝的裝置（或點一個群組），按「Install to N devices」（或按 Return）
4. 在下方看每支裝置的結果；細節在 Log 抽屜（⇧⌘L）
5. 按列上的「Cancel」取消單支，或「Cancel All」（⌘.）全部取消
6. 開啟「Launch after install」，安裝成功後會自動啟動 App
7. Xcode 重新 build 後按「Install Again」（⌘R），或在新 build 提示按「Install to Last Batch」

---

## 🚀 主要功能

- **一次裝到多支裝置**：勾選裝置後一起安裝，每支各自進行，最多同時 3 支（ios-deploy 與 Wi‑Fi 裝置一次一支）；沒就緒的裝置會略過，不會擋住整批；可取消單支或全部；「Install Again」（⌘R）用最新 build 重裝上一批。
- **每支裝置的清楚結果**：每支一列（已安裝／失敗附原因／略過附原因／已取消），上方有總結（例如「2/3 installed · 0:05」）；相同錯誤只說明一次並附下一步；可「Retry Failed」、單支「Retry」、「Launch All」、「Copy Summary」（只含裝置名稱）。常見失敗會翻成說明：未信任、Developer Mode 未開、描述檔不含此裝置、裝置鎖定、描述檔過期、空間不足、Wi‑Fi 連不到或逾時。視窗不在前景時，整批完成會發通知。
- **安裝前檢查**：iOS 低於 App 的最低版本、只支援 iPhone 的 App 遇到 iPad（或相反）、裝置不在描述檔內、描述檔過期，會在裝置下方標示並略過；可勾「Install anyway」強制安裝。
- **裝置群組**：把勾選的裝置存成具名群組（Groups 旁的 +，右鍵可更新、改名、刪除）。用群組裝過某個 App 後，下次選到該 App 會自動勾好群組中已連線的成員（依 bundle id 記住）；沒連線的成員以上次看到的名稱列出。
- **最近的 Xcode build**：列出 DerivedData 中所有專案最新的 10 個實機 build（名稱、版本、configuration、專案、build 時間），點一下即選取；可用「Add Search Folder…」加入其他資料夾。Xcode 完成所選 App 的新 build 時會出現提示，可安裝到上一批；**絕不自動安裝**。
- **自動偵測裝置（USB 與 Wi‑Fi）**：以 `xcrun devicectl` 列出實機，網路配對的 Wi‑Fi 裝置也會列出；每列標示 USB／Wi‑Fi 與使用的工具；未配對、Developer Mode 未開會直接提示；重新整理會保留勾選，安裝中不能重新整理。
- **安裝後啟動**（devicectl 裝置）。
- **拖放或按「Choose…」選 `.app`**，顯示圖示、名稱、版本、bundle id、build 時間、路徑；「Open Build Folder」開啟 DerivedData。
- **即時 Log**：收在底部抽屜（⇧⌘L），每行標示裝置名稱、可只看某一支；可選取、可按「Copy」複製，自動捲動與裁切。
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

安裝前檢查不通過時，裝置會被略過並在下方說明：**Needs iOS …**（更新裝置或降低 deployment target 後重新 build）、**supports iPhone only／iPad only**（在 Xcode 加入裝置類型後重新 build）、**not in the app's provisioning profile**（在 Apple Developer 帳號註冊裝置，Xcode 可代勞，再重新 build）、**provisioning profile expired**（在 Xcode 重新 build）。若判斷有誤，勾「Install anyway」。

無法辨識的錯誤會顯示工具原本的訊息；可在 Log 按「Copy」複製完整輸出。

---

## 🔧 選用：`ios-deploy`

```bash
brew install ios-deploy
```

測試時可用 `defaults write com.tw.AppDeployX ForceBackend ios-deploy`（或 `devicectl`）強制使用某個工具，`defaults delete com.tw.AppDeployX ForceBackend` 恢復自動；沒有 UI。

同時安裝的數量預設 3 支，可用 `defaults write com.tw.AppDeployX MaxConcurrentInstalls 2`（1 表示一支一支裝）調整，`defaults delete com.tw.AppDeployX MaxConcurrentInstalls` 恢復預設。

---

## 🛠️ 從原始碼編譯

- 用 Xcode（需 macOS 26 SDK）開啟 `AppDeployX.xcodeproj`，執行 `AppDeployX` scheme。
- 單元測試：`xcodebuild test -project AppDeployX.xcodeproj -scheme AppDeployX -destination 'platform=macOS'`
- 簽章＋公證的 release：`DEVELOPER_ID_APPLICATION=... NOTARY_PROFILE=... scripts/release.sh`，產出在 `dist/`（不進 git）。簽章身分與 notary profile 只從環境變數讀取。
- App 內含 Sparkle：腳本會先由內往外簽 Sparkle 的各個元件再簽 App；`Config/AppDeployX-Info.plist` 的 Sparkle 公鑰還是 placeholder 時，腳本會拒絕執行。金鑰設定、appcast、Homebrew cask 與完整發布順序見 [docs/releasing.md](docs/releasing.md)。

---

## 📝 版本說明

- [1.2.0](docs/release-notes/1.2.0.md)、[1.1.0](docs/release-notes/1.1.0.md)（皆含中文摘要）；所有下載見 [GitHub Releases](https://github.com/g761007/AppDeployX/releases)。
- 1.2.0 已知限制：還沒有安裝進度百分比（顯示轉圈）；尚未在實機驗證 3 支以上同時安裝、透過 Wi‑Fi 安裝、裝置鎖定時安裝。

---

## ⚠️ 注意事項

- 必須關閉 App Sandbox：需要執行外部工具（`xcrun devicectl`、`ios-deploy`）、讀取任意位置的 `.app`、開啟 DerivedData。
- 不上架 Mac App Store；以 Developer ID 簽章、公證後發佈。

---

## 📄 授權

AppDeployX 使用 MIT License，詳情見 [LICENSE](LICENSE)。

<br/>
