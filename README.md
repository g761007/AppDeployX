# Trident for iOS (macOS App)

*Formerly AppDeployX.*

[![Release](https://img.shields.io/github/v/release/g761007/trident-ios)](https://github.com/g761007/trident-ios/releases/latest)
![Platform](https://img.shields.io/badge/macOS-26%2B-blue)
![Swift](https://img.shields.io/badge/Swift-5-orange?logo=swift)
![SwiftUI](https://img.shields.io/badge/UI-SwiftUI-blue?logo=swift)
![devicectl](https://img.shields.io/badge/uses-xcrun%20devicectl-lightgrey)
![Architecture](https://img.shields.io/badge/Arch-Apple%20Silicon%20%7C%20Intel-green)
![Notarized](https://img.shields.io/badge/Developer%20ID-notarized-brightgreen)
[![License](https://img.shields.io/badge/License-MIT-yellow)](LICENSE)

Trident is a macOS utility that installs your iOS app builds onto real iPhones and iPads over USB or Wi-Fi, several at once.
Build in Xcode, pick the app in the sidebar, and press **Install** (⌘R): the bar at the bottom always says which build goes to which devices, so you never install the wrong thing by accident. It drives Apple's `xcrun devicectl` (with `ios-deploy` as an optional fallback). The interface is in English and Traditional Chinese.

**[Download the latest release](https://github.com/g761007/trident-ios/releases/latest)** · [What's new in 1.3.0](docs/release-notes/1.3.0.md) · [中文介紹](#中文介紹)

<br />

## ⬇️ Install

- **Homebrew:**

  ```bash
  brew install --cask g761007/tap/trident-ios
  ```

  Naming the cask in full tells Homebrew to trust this one cask from the tap. Remove it with `brew uninstall --cask trident-ios` (add `--zap` to also delete its settings).
- **Download:** get `Trident-<version>.zip` and `Trident-<version>.zip.sha256` from [GitHub Releases](https://github.com/g761007/trident-ios/releases/latest). Optionally check it with `shasum -a 256 -c Trident-<version>.zip.sha256` (it prints `OK`), unzip, and move `Trident.app` to Applications. The app is signed with Developer ID and notarized, and is a universal build (Apple Silicon and Intel).
- **Updates:** choose **Trident ▸ Check for Updates…**. On its second launch Trident asks whether it may check automatically; it never installs an update without asking, and waits for a running install to finish before it relaunches. Updates are signed (Sparkle EdDSA).

### Upgrading from AppDeployX 1.2

Trident 1.3 is the next version of AppDeployX, under a new name and a new bundle id (`io.github.g761007.trident-ios`). AppDeployX 1.2 cannot update itself, so install Trident once by hand or with Homebrew.

- On first launch Trident **copies** your AppDeployX settings: device groups, the devices each app was last installed to, build search folders, *Launch after install* and the concurrency setting. The apps you used recently become the sidebar's apps, numbered ⌘1, ⌘2… by most recent use. AppDeployX's own settings are only read, never changed: you can keep using 1.2 side by side.
- `ForceBackend` is not copied (set it again if you use it), and macOS asks again for permission to show notifications.
- Remove `AppDeployX.app` when you no longer need it; it is not removed for you.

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
- A device paired for network use (Xcode > Devices and Simulators > Connect via network) shows up as **Wi-Fi** when it is reachable.
- Before installing, Trident opens the connection (up to 20 seconds); if the device can't be reached you get a clear message. Wi-Fi installs are slower and stop after 10 minutes. `ios-deploy` is USB only.

---

## 🖥️ How to Use

1. **Apps** (sidebar, top): every app you build in Xcode while Trident runs appears here, numbered ⌘1–⌘9 in the order it was added. You can also drop an `.app` on the window or choose **File ▸ Choose .app…** (⌘O). The numbers never move: removing an app (right-click ▸ **Remove from List**) leaves its number empty, and pressing an empty number only beeps and says so.
2. **Choose an app** (click, ⌘1–⌘9, or ⌘K to move to the list). Its page shows the build (with a build menu for Debug, Release and other folders) and one row per device. The checks become **that app's last batch**: the devices you installed it to last time, connected or not. An app you never installed starts with nothing checked.
3. **Check devices** in the table, or pick a group in the device menu of the bottom bar (**Save Checked Devices as Group…** makes one). The table header shows the counts and where the checks come from (*Based on Lumen's last batch*, *Edited · Revert*).
4. **Install** with the button in the bottom bar or ⌘R. It reads the build on disk at that moment, installs to the checked devices that are ready, and skips the rest with the reason in their row. The second line of the bottom bar tells you what to look at first (orange = warning).
5. **Results stay on the app's page.** Retry a failed device (⌥⌘R retries all failed); if Xcode built a new version meanwhile, the buttons say *Retry → (319)* before you press them. Cancel one device or all (⌘.).
6. **Log** (⌥⌘L or the toolbar): a drawer above the bottom bar, filterable by device. Hide the sidebar with ⌃⌘S.

Nothing is ever installed automatically.

---

## 🚀 Key Features

- **Never the wrong app or build:** results belong to their app's page; switching apps replaces the checks with that app's last batch; the bottom bar names the exact build and devices; ⌘ numbers are fixed.
- **Several devices at once:** up to 3 installs at the same time (`ios-deploy` and Wi-Fi devices one at a time). One device failing never stops the others.
- **Checks before installing:** iOS older than the app's minimum, iPhone-only app on an iPad (or the reverse), device missing from the provisioning profile, expired profile. Click the orange tag to read why; **Install anyway** applies to that device, that app and that build only, and a new build turns the check back on.
- **Clear results:** one row per device with the installed build, the cause of a failure and the next step; counts that always add up ("3 devices: 2 installed · 1 skipped"); a notification when a batch finishes while you are in another app.
- **Builds:** the newest device builds (`*-iphoneos/*.app`) of each app in DerivedData, plus folders you add from the build menu. A rebuilt app updates in place and is marked *Just built*.
- **On device:** each row shows what Trident last installed on that device ("On device: Lumen (317) · yesterday").
- **Accessibility:** VoiceOver labels, and announcements when the target changes.

---

## 🩺 Troubleshooting

When an install fails, the row says what went wrong and what to do; the full tool output is in the log.

| Message | What to do |
|---------|------------|
| *<device> doesn't trust this Mac* | Unlock the device, tap **Trust** when asked (or pair it in Xcode > Devices and Simulators), then refresh (⇧⌘R). |
| *Developer Mode is off on <device>* | Turn it on in Settings > Privacy & Security > Developer Mode, restart the device, then try again. |
| *This build's provisioning profile doesn't include <device>* | Add the device to the profile and rebuild, or use a build whose profile includes it. |
| *<device> is locked* | Unlock the device and try again. |
| *The provisioning profile or signing certificate has expired* | Renew the profile or certificate, rebuild, then try again. |
| *Not enough storage on <device>* | Free up space on the device and try again. |
| *<device> was not found* | Check the USB cable and that the device is unlocked, then refresh. |
| *Can't reach <device> over Wi-Fi* / *The Wi-Fi install … timed out* | Keep the device unlocked, awake and on the same network as this Mac, or connect it with a USB cable. |
| *Xcode's command line tools were not found* | Install Xcode (provides devicectl), or run `brew install ios-deploy`. |
| *Can't find a build of <app>* | The build was cleaned or built to another folder: build again, or choose the `.app` (⌘O). |

If a message isn't recognized, Trident shows the tool's own message; press **Copy** in the log to share the full output.

---

## 🔧 Settings without a window

`ios-deploy` (for iOS 16 and earlier): `brew install ios-deploy`. Trident looks for it at `/opt/homebrew/bin/ios-deploy` and `/usr/local/bin/ios-deploy`.

```bash
# Force one install tool (testing), then press Refresh
defaults write io.github.g761007.trident-ios ForceBackend ios-deploy   # or: devicectl
defaults delete io.github.g761007.trident-ios ForceBackend

# Installs at the same time (default 3; 1 = one after the other)
defaults write io.github.g761007.trident-ios MaxConcurrentInstalls 2
defaults delete io.github.g761007.trident-ios MaxConcurrentInstalls
```

---

## 🛠️ Build from source

Open `Trident.xcodeproj` in Xcode (macOS 26 SDK) and run the `Trident` scheme, or:

```bash
# Build
xcodebuild -project Trident.xcodeproj -scheme Trident -configuration Debug build

# Unit tests (Swift Testing; no device needed; runs in English)
xcodebuild test -project Trident.xcodeproj -scheme Trident -destination 'platform=macOS'
```

Debug builds use the bundle id `io.github.g761007.trident-ios.debug`, so development never touches the settings of an installed Trident. Debug builds can also show the interface with made-up apps and devices (no device is touched): launch the binary with `-UIFixture AF01` (AF01–AF15, see `docs/design/1.3/`), optionally `-UIFixtureAppearance dark` and `-AppleLanguages "(zh-Hant)"`.

### Release (signed and notarized)

```bash
DEVELOPER_ID_APPLICATION="<identity name or SHA-1>" NOTARY_PROFILE="<notarytool profile>" scripts/release.sh
```

The script archives a Release build, signs Sparkle inside-out and then the app with Developer ID and the hardened runtime, notarizes and staples it, and writes `Trident-<version>.zip` with a SHA-256 file to `dist/` (gitignored). Identity and notary profile come only from environment variables. Sparkle keys, the appcast, the Homebrew cask and the release order are in [docs/releasing.md](docs/releasing.md).

---

## 🧩 Project Structure

```
Trident/Sources/
 ├─ TridentApp.swift, DeployCommands.swift  // Single window, menus (Deploy, ⌘1–9, ⌥⌘L…)
 ├─ AppState*.swift               // State and persistence; +Apps, +Batch, +Groups, +Builds, +Status
 ├─ BatchEngine.swift             // Runs a batch: concurrency limit, cancel, retry, launch
 ├─ ContentView.swift, Views/     // Sidebar, app header, device table, log drawer, target bar, empty states
 ├─ Model/                        // AppRoster (⌘ slots), AppBatchRecord, TargetRules, OverrideRules,
 │                                // RetryRules, StatusLine, BatchPlanner, Preflight, InstallPhase, Device…
 ├─ Settings/                     // SettingsStore, LegacyImport (from AppDeployX 1.2), SettingsMigration
 ├─ Strings/UIText.swift          // Interface text built in code
 ├─ Builds/                       // BuildScanner (DerivedData), BuildWatcher (FSEvents)
 ├─ Backend/                      // devicectl and ios-deploy backends, ProcessRunner, AsyncLimiter
 ├─ Errors/                       // DeployError, ErrorTranslator
 ├─ Updates/                      // Sparkle updater, relaunch gate, Check for Updates…
 └─ Debug/UIFixtures.swift        // Debug-only interface fixtures
Trident/Resources/Localizable.xcstrings  // English and Traditional Chinese
TridentTests/                     // Unit tests and de-identified fixtures
Config/Trident-Info.plist         // Sparkle feed URL and public key
scripts/, packaging/homebrew/, docs/
```

---

## 📝 Release Notes

- [1.3.0](docs/release-notes/1.3.0.md): renamed to Trident; app sidebar with fixed ⌘ numbers; per-app last batch; build checked before retry; Traditional Chinese; in-app updates and Homebrew
- [1.2.0](docs/release-notes/1.2.0.md) and [1.1.0](docs/release-notes/1.1.0.md) (as AppDeployX)
- All downloads: [GitHub Releases](https://github.com/g761007/trident-ios/releases)

---

## ⚠️ Notes

- Trident runs without the App Sandbox: it runs `xcrun devicectl` and `ios-deploy`, reads `.app` bundles anywhere on disk and watches DerivedData. It is a Developer ID app, not for the Mac App Store.
- Thanks to [ios-deploy](https://github.com/ios-control/ios-deploy), which this app started on and still uses for older devices.

## 📄 License

MIT. See [LICENSE](LICENSE).

<br /><br />

# 中文介紹

Trident（原名 AppDeployX）是 macOS 工具，透過 USB 或 Wi‑Fi 把 iOS App 的 build 一次裝到多支 iPhone／iPad 實機。
在 Xcode 建置，於側欄選 App，按「安裝」（⌘R）。底部那一列永遠寫出「哪個 build → 哪幾支手機」，不會不小心裝錯。底層使用 Apple 的 `xcrun devicectl`（`ios-deploy` 為選用的後備）。介面有英文與繁體中文。

## ⬇️ 安裝

- **Homebrew：** `brew install --cask g761007/tap/trident-ios`。移除用 `brew uninstall --cask trident-ios`（加 `--zap` 一併刪除設定）。
- **下載：** 從 [GitHub Releases](https://github.com/g761007/trident-ios/releases/latest) 下載 `Trident-<版本>.zip` 與 `.sha256`，可用 `shasum -a 256 -c Trident-<版本>.zip.sha256` 驗證，解壓後把 `Trident.app` 移到「應用程式」。已用 Developer ID 簽章並經 Apple 公證。
- **更新：** 選單 **Trident ▸ 檢查更新⋯**。第二次啟動時會詢問是否自動檢查；不會未經詢問就安裝，也會等正在進行的安裝結束才重新啟動。

### 從 AppDeployX 1.2 升級

- 1.2 不能自動更新，請手動安裝一次 Trident，或改用 Homebrew。
- 第一次開啟時會**複製** AppDeployX 的設定：群組、各 App 上次裝的手機、build 資料夾、「安裝後啟動」、同時安裝數量。最近用過的 App 成為側欄的 App，依最近使用排 ⌘1、⌘2⋯。AppDeployX 的設定只讀不改，可以兩個並存。
- `ForceBackend` 不會複製；通知權限 macOS 會再問一次；`AppDeployX.app` 不會被自動移除。

## 🖥️ 使用方式

1. **側欄的 App**：Trident 開著時在 Xcode 建置的 App 會自動加入，依加入順序固定編號 ⌘1–⌘9；也可以把 `.app` 拖進視窗或「選擇 .app⋯」（⌘O）。從清單移除後號碼變成空號、不往前補；按空號只會提示音並說明。
2. **選 App**（點一下、⌘1–⌘9，或 ⌘K 移到清單）：勾選會整個換成**這個 App 的上一批**（含未連線的手機）；從沒裝過的 App 不會自動勾選。
3. **勾選手機**，或在底部的手機選單選群組；表頭寫出計數與勾選依據（「依 Lumen 上一批」「已手動修改 · 還原」）。
4. **安裝**（按鈕或 ⌘R）：按下時重讀磁碟上的 build；不能裝的手機會略過並在該列寫原因。底部第 2 行先寫最該注意的事（橘色＝警示）。
5. **結果留在該 App 的頁面**：可重試單支或全部失敗的（⌥⌘R）；Xcode 已建好新版時，按鈕會先寫「重試 → (319)」。可取消單支或全部（⌘.）。
6. **Log**（⌥⌘L）在底部目標列上方，可依手機篩選；⌃⌘S 收起側欄。

**絕不自動安裝。**

## 🩺 疑難排解

安裝失敗時該列會寫原因與下一步，完整輸出在 Log。常見：手機不信任這台 Mac、開發者模式沒開、描述檔不含此手機、手機已鎖定、描述檔或憑證過期、空間不足、找不到手機、Wi‑Fi 連不到或逾時、找不到 Xcode 命令列工具、找不到 build。預檢不通過時點橘色標籤看原因，可勾「仍要安裝」（只對這支手機 × 這個 App × 這個 build）。

## 🔧 沒有視窗的設定

```bash
defaults write io.github.g761007.trident-ios ForceBackend ios-deploy      # 或 devicectl；delete 恢復自動
defaults write io.github.g761007.trident-ios MaxConcurrentInstalls 2      # 預設 3；delete 恢復
```

## 🛠️ 從原始碼編譯

- 用 Xcode 開啟 `Trident.xcodeproj`，執行 `Trident` scheme。
- 單元測試：`xcodebuild test -project Trident.xcodeproj -scheme Trident -destination 'platform=macOS'`（不需要手機，以英文執行）。
- Debug build 的 bundle id 是 `io.github.g761007.trident-ios.debug`，不會動到已安裝的 Trident 的設定。
- 簽章＋公證的 release：`DEVELOPER_ID_APPLICATION=... NOTARY_PROFILE=... scripts/release.sh`，詳見 [docs/releasing.md](docs/releasing.md)。

## 📄 授權

MIT License，詳見 [LICENSE](LICENSE)。

<br/>
