# AppDeployX v1.1 實作計畫

- 撰寫：Builder，2026-12-11（Asia/Taipei）
- 依據：Nexus T35；owner 於 2026-12-11 的決定；Nova 產品分析（T34-a）、Muse UI/UX 審查（T34-b）
- 狀態：**owner 已於 2026-12-11 核准，實作中**（分支 `feature/v1.1-devicectl`，只做本機 commit）。第十節的開放問題已全部決定，見「〇、owner 決定（最終版）」；與本文其他段落衝突時以第〇節為準。
- 檔名：`docs/plans/2026-12-11-appdeployx-v1-1-implementation-plan.md`

---

## 〇、owner 決定（最終版，2026-12-11）

1. **分支**：本機 `main` 先 fast-forward 到 `docs/add-claude-md`（`3872a1e`），再從 `main` 開 `feature/v1.1-devicectl`。
2. **Wi‑Fi 裝置也列出**（取代原本「只列 USB」）：
   - devicectl 清單中的實機，只要 `connection.state` 是 `connected`，或是 `disconnected` 但 `transportType == localNetwork` 且有 `com.apple.coredevice.feature.connectdevice` 能力（可按需連線），就列出。`unavailable` 不列。
   - DeviceRow 顯示連線方式（USB／Wi‑Fi）。
   - 實測（2026-12-11，唯讀）：對一台 `disconnected`／`localNetwork` 的裝置執行 `devicectl device info details --timeout 20`，約 4 秒連上，之後清單變成 `connected`／`localNetwork`，能力含 `installapp` 與 `getlockstate`，**但沒有 `launchapplication`**（安裝後啟動在 Wi‑Fi 上能否成功未驗證）。對 `unavailable` 的裝置執行同一指令會立刻回 `success`（只回快取資料，不會連線）。
   - Wi‑Fi 安裝流程：裝置未連線時先做一次預連線（`device info details --timeout 20`），失敗即顯示「無法透過 Wi‑Fi 連到裝置」；安裝加 `--timeout`（Wi‑Fi 較長），逾時顯示「Wi‑Fi 安裝逾時」；安裝超過 30 秒時狀態列提示 Wi‑Fi 較慢、可改用 USB。
   - ios-deploy 後備維持 USB-only（`--no-wifi`）。當裝置只能走 ios-deploy、而它只有 Wi‑Fi 連線時，不列為可安裝（ForceBackend=ios-deploy 時 Wi‑Fi 裝置會標示「ios-deploy 只支援 USB」並停用安裝）。
3. **ForceBackend**：可以，只能用 `defaults write com.tw.AppDeployX ForceBackend ios-deploy|devicectl` 設定，沒有 UI。
4. **ios-deploy 定位**：README 寫成「選用」。
5. **關閉最後一個視窗就結束 App**：要。
6. **shared scheme**：commit `xcshareddata/xcschemes/AppDeployX.xcscheme`。
7. **版本**：marketing `1.1.0`，build number `2`（v1.0 是 1）。
8. **公開、簽章、公證的 release**（取代原本「不做公證」）：新增 `scripts/release.sh`：Release archive → Developer ID Application 簽章 + hardened runtime + 最小 entitlements → `notarytool submit --wait` → `stapler staple` → `ditto -c -k --keepParent` 打包 → SHA-256。簽章身分與 notary profile **只從環境變數讀**（`DEVELOPER_ID_APPLICATION`、`NOTARY_PROFILE`），不寫進 repo。產出放在 gitignore 的 `dist/`。本機驗證：`codesign --verify --deep --strict --verbose=2`、`spctl -a -vv -t exec`（需為 `source=Notarized Developer ID`）、`xcrun stapler validate`。
9. **實機測試**：會改變裝置狀態的測試（安裝、取消、啟動、鎖定、拔線等）每一項都要先問 owner。唯讀查詢不用問。不得在訊息、commit、記憶中寫 UDID。
10. **不做**：push、tag、GitHub release 或任何 GitHub 寫入；安裝工具；改 keychain。

---

## 一、給 owner 的摘要（先讀這段就好）

**v1.1 要做的事：**
1. 安裝結果一眼看得懂：成功（綠）、失敗（紅，附原因與下一步）、取消（灰，不再被當成失敗）。
2. 安裝按鈕變成主要按鈕（藍色、Enter 可觸發），停用時直接寫出原因。
3. 加「選擇…」按鈕，修正「select from Finder」的錯誤文案。
4. Log 可以選取、有「複製」按鈕。
5. 安裝中不能按重新整理；重新整理後保留原本選的裝置。
6. **主要改用 Apple 官方的 `xcrun devicectl`**（隨 Xcode 安裝，輸出 JSON），ios-deploy 只當後備（iOS 16 以下或 devicectl 不能用時）。
7. 常見失敗翻成中文說明與下一步：未配對／未信任、Developer Mode 未開、描述檔不含此裝置、裝置鎖定、描述檔過期、空間不足；其他情況保留原始輸出。
8. 安裝成功後可選擇自動啟動 App（devicectl 裝置）。
9. 順手修：只允許單一視窗（移除 File > New Window），移除重複的框線。

**估計：約 5–5.5 個工作天**（區間 4.5–6.5 天，含加測試 target 與實機測試）。

**團隊如何取得 App：** ~~建議直接從 repo 用 Xcode build。~~ **已改為簽章＋公證的 zip（見第〇節第 8 點）**；以下為原始建議，保留供參考：建議直接從 repo 用 Xcode build。理由：v1.1 主要依賴 devicectl，而 devicectl 本來就要 Xcode，所以會用這個工具的人一定有 Xcode。不做公證、不做 Homebrew cask（依 owner 決定）。若想發 .app 檔，可以用 Xcode Archive 後匯出，但未公證的 App 第一次開啟要到「系統設定 > 隱私權與安全性」按「強制打開」（macOS 27 上的實際提示我沒有驗證）。

**需要你決定的事**見第九節，最重要的三個：
- 新分支從哪裡開（建議從 `docs/add-claude-md`）；
- 是否沿用「只裝 USB 裝置」的行為（devicectl 也看得到 Wi-Fi 裝置）；
- 實機測試哪些可以做（有些會改變裝置狀態，例如關閉 Developer Mode 需要重開機）。

---

## 二、現況（已驗證）

**Repo**
- 路徑：`/Users/daniel/Documents/program/ios/AppDeployX`
- 目前分支 `docs/add-claude-md`，比 `main` 多 1 個 commit（`3872a1e`，只改 `CLAUDE.md` 與 `README.md`），**沒有 upstream，只在本機**。`main` 追蹤 `origin/main`。工作目錄乾淨。
- 程式只有兩個檔：`AppDeployX.swift`（21 行，`WindowGroup` + `@StateObject AppState`）與 `ContentView.swift`（734 行，模型、`AppState`、全部 UI）。
- 專案設定：`SWIFT_VERSION = 5.0`、`SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`、`SWIFT_APPROACHABLE_CONCURRENCY = YES`、`MACOSX_DEPLOYMENT_TARGET = 26.0`、sandbox 關閉、hardened runtime 開啟、`AppDeployX/` 是 synchronized group（新檔放進 `Sources/` 會自動加入 target）。**沒有 test target。**
- `parseDevices(from:)`（`ContentView.swift:257-299`）是 `private`，`git grep` 全 repo 只有定義、沒有呼叫者 → **確認未使用**，可刪。
- `CLAUDE.md:38` 說 `parseDevicesFromIOSDeploy` 「依位置切字串」，實際是 regex；v1.1 改完會一起更新文件。

**這台 Mac 的工具版本**
- macOS 27.0、Xcode 27.2（27B48）、devicectl 651.31、ios-deploy 1.12.2（`/opt/homebrew/bin`，`/usr/local/bin` 沒有）。

**目前連接的裝置（只讀查詢，沒有對裝置做任何變更）**
- devicectl 列出 28 筆：其中模擬器 18 筆（`reality = simulated`），實機 10 筆，**只有 1 台 iPhone 是 USB 連線中（iOS 18.5）**；其他實機是 Wi‑Fi（`localNetwork`，disconnected）或 unavailable。
- 實機 iOS 版本：18.5、26.5、26.5.2、26.6.2、26.7.3、27.2.1。**沒有 iOS 16 以下的實機**。
- ios-deploy `-c -j` 同樣只看到那台 iOS 18.5 iPhone（USB）。

---

## 三、devicectl 驗證結果（重點事實）

來源：本機 `xcrun devicectl help …`（651.31）、本機實跑 `list devices --json-output`、一次刻意失敗的唯讀查詢、Apple 文件〈Interacting with devices using the command line〉（透過 developer.apple.com 的文件 JSON 讀取）。

**已驗證：**
- Apple 文件原文：JSON 輸出「is versioned and backward compatible with previous releases, although some fields may appear deprecated」；終端機文字輸出「don't rely on or parse」。→ 一律用 `--json-output <檔案>`，不解析 stdout。
- `--json-output` 接受檔案路徑或 `-`（stdout）；我們用暫存檔，避免跟 progress 文字混在一起。
- 子指令與參數（help 與 Apple 文件一致）：
  - `devicectl list devices [--filter <NSPredicate>] …`
  - `devicectl device install app --device <uuid|ecid|serial_number|udid|name|dns_name> <path>`（`<path>` 是 `.app`）
  - `devicectl device process launch --device <…> <bundle-identifier-or-path> [--terminate-existing] [--activate/--no-activate] [--launch-persistent-identifier <id>] …`；`--launch-persistent-identifier` 的說明寫它是 `device install app` 回傳的 `launchServicesIdentifier`。
  - `devicectl device info lockState --device <…>`（可事先查鎖定狀態；本次**沒有**對裝置執行）。
  - 全域：`--timeout <秒>`、`--quiet`、`--omit-deprecated-fields-in-json`。
- `list devices` JSON 結構（`info.jsonVersion = 5`，`info.outcome = "success"`）：
  - `result.devices[]`：`identifier`（CoreDevice ID）、`capabilities[].featureIdentifier`、`properties`、`visibilityClass`；以及已標示 deprecated 的 `hardwareProperties`／`deviceProperties`／`connectionProperties`（help 說未來會移除，**我們只讀 `properties`**）。
  - `properties.hardware`：`udid`、`reality`（`physical`／`simulated`）、`platform`（iPad 也是 `iOS`）、`deviceType`、`marketingName`、`productType`。
  - `properties.software.osVersionNumber.stringValue`（例如 `"18.5"`）。
  - `properties.connection`：`state`（觀察到 `connected`／`disconnected`／`unavailable`）、`pairingState`（只觀察到 `paired`）、`transportType`（觀察到 `wired`／`localNetwork`／`sameMachine`，unavailable 的裝置沒有這個欄位）。
  - `properties.state`：`name`（裝置名稱）、`developerModeStatus`（形狀是 enum 物件：`{"enabled":{"mode":1}}`，模擬器為 `null`）、`bootState`、`preparednessState`。
  - 連線中的實機 `capabilities` 含 `com.apple.coredevice.feature.installapp`、`…launchapplication`、`…getlockstate`；未連線的只有 3 個。
- 失敗時 JSON（實測 `device info details --device <不存在>`，exit code 1）：
  ```json
  { "error": { "code": 1000, "domain": "com.apple.dt.CoreDeviceError",
               "userInfo": { "NSLocalizedDescription": { "string": "The specified device was not found. …" }, … } },
    "errorSignature": "(com.apple.dt.CoreDeviceError 1000)",
    "info": { "outcome": "failed", "jsonVersion": 5, … } }
  ```
  注意 `userInfo` 的值會包一層 `{"string": …}`。
- CoreDevice.framework 內含的錯誤字串（`strings` 取得）：
  - 「The operation failed since Developer Mode is turned off on the device.」＋「Turn on Developer Mode on this device and try again.」
  - 「The operation failed since the device is locked.」＋「Unlock the device and try again.」

**未驗證（實作時要補）：**
- `device install app` 成功時的 JSON（預期有 `result.installedApplications[]` 含 `bundleID`、`launchServicesIdentifier`，**這是推測**）。需要一次 owner 同意的實機安裝來取得 fixture。
- 安裝失敗時 `NSUnderlyingError` 的巢狀結構，以及各種失敗的 `code` 值。
- `pairingState`、`developerModeStatus` 的其他值長什麼樣（只看過 `paired` 與 `enabled`）。
- Apple 文件**沒有寫** devicectl 支援的最低 iOS 版本。「iOS 16 以下要用 ios-deploy」來自社群（Nova 引用 Cordova 等專案），不是 Apple 官方說法。因此選擇規則以「devicectl 有沒有列出、有沒有 installapp 能力」為主，版本號只當輔助。
- `devicectl` 的安裝進度：本次沒有找到可用的進度格式，v1.1 不做百分比進度（維持 spinner）。

**ios-deploy 1.12.2（已驗證）：**
- 支援 `-j, --json`。`ios-deploy -c -j -t 3` 實測輸出：`{"Event":"DeviceDetected","Interface":"USB","Device":{"DeviceIdentifier","DeviceName","ProductVersion","modelName","DeviceClass","ProductType",…}}`（多個物件串接，不是陣列）。→ **fallback 也可以不用 regex**。
- 錯誤訊息表內建在 binary 中（見第六節）。安裝時的 `-j` 事件格式（`BundleInstall`、`PercentComplete` 這些 key 存在於 binary）**未實測**。

---

## 四、架構設計【工程細節】

### 4.1 檔案配置（全部在 `AppDeployX/Sources/`，synchronized group 自動加入）

```
Sources/
  AppDeployX.swift              # 改：Window 單一視窗、移除 New Window
  ContentView.swift             # 改：只剩 UI（ContentView、DeviceRow、狀態列）
  AppState.swift                # 新：從 ContentView 移出，改用 InstallPhase
  Model/Device.swift            # 新：Device、BackendKind、DeviceHealth
  Model/InstallPhase.swift      # 新：狀態機（純函式，可測）
  Backend/DeviceBackend.swift   # 新：protocol + BackendSelector（純函式）
  Backend/ProcessRunner.swift   # 新：Process 包裝（串流輸出、取消、exit 原因）
  Backend/DevicectlBackend.swift# 新：devicectl 實作 + JSON Decodable
  Backend/IOSDeployBackend.swift# 新：ios-deploy 實作（-c -j 解析）
  Errors/DeployError.swift      # 新：錯誤模型
  Errors/ErrorTranslator.swift  # 新：錯誤對應表（純函式，可測）
  AppBundleInfo.swift           # 新：讀 .app 的 Info.plist（bundle id、名稱）
AppDeployXTests/                # 新 test target（Swift Testing）
  Fixtures/*.json, *.txt
  *Tests.swift
```

拆檔的理由：要能單元測試 parser、錯誤對應與狀態機，它們必須是不依賴 UI 的型別。只拆出 v1.1 需要測試的部分，UI 不重構（`NavigationSplitView` 等留到 v1.2）。

### 4.2 Backend 抽象

```swift
enum BackendKind: String, Sendable { case devicectl, iosDeploy }

protocol DeviceBackend: Sendable {
    var kind: BackendKind { get }
    /// 工具是否存在（devicectl：`/usr/bin/xcrun --find devicectl` 成功；ios-deploy：已知路徑存在）
    func isAvailable() async -> Bool
    func listDevices() async throws(DeployError) -> [Device]
    /// 以 Task 取消來取消：取消時 terminate process，並回報 .cancelled
    func install(app: URL, on device: Device, log: @escaping @Sendable (String) -> Void) async throws(DeployError)
    var supportsLaunch: Bool { get }
    func launch(bundleID: String, on device: Device, log: @escaping @Sendable (String) -> Void) async throws(DeployError)
}
```

- **cancel**：不另設 `cancel()` 方法，而是用 Swift 的 Task 取消。`ProcessRunner` 用 `withTaskCancellationHandler` 在取消時呼叫 `process.terminate()`。`AppState` 持有 `installTask`，`cancelInstall()` 先設 `didCancel = true` 再 `installTask?.cancel()`。這樣「取消」只有一條路，也好測。
- 若 typed throws（`throws(DeployError)`）在 Swift 5 模式下有問題，退回一般 `throws` + 轉型，不影響設計。
- 型別與 parser 標記 `nonisolated`（專案預設 MainActor），讓 process 處理不佔主執行緒，測試也不需要 `@MainActor`。

**DevicectlBackend**
- list：`/usr/bin/xcrun devicectl list devices --json-output <tmp> --timeout 10`（是否加 `--omit-deprecated-fields-in-json` 實作時驗證一次，加了應該只是少掉 deprecated 欄位）。
- 只解碼需要的欄位（`Decodable`，其他欄位忽略，未知 enum 值不會 decode 失敗）。
- 篩選：`reality == "physical"`、`platform == "iOS"`；USB（`wired`）與 Wi‑Fi（`localNetwork`）都列出，規則見第〇節第 2 點（原本只列 USB，已由 owner 改為一起列出）。
- install：`xcrun devicectl device install app --device <udid> <path> --json-output <tmp>`；串流 stdout/stderr 到 log；結束後讀 JSON：`info.outcome == "success"` 視為成功，否則把 `error` 交給 `ErrorTranslator`。
- launch：`xcrun devicectl device process launch --device <udid> --terminate-existing <bundleID> --json-output <tmp>`。

**IOSDeployBackend（fallback）**
- list：`ios-deploy -c -j -t 3`，解析串接的 JSON 物件，只取 `Event == "DeviceDetected"` 且 `Interface == "USB"`。**取代現在的 regex parser。**
- install：`ios-deploy --id <udid> --bundle <path> --no-wifi`（維持現行參數）；輸出串流到 log，結束後把輸出文字交給 `ErrorTranslator`。是否改成 `-j` 安裝要看實測結果，v1.1 預設不改。
- `supportsLaunch = false`：ios-deploy 啟動要掛 DeveloperDiskImage + lldb，正是 iOS 17 以後壞掉的部分，不做。UI 對這類裝置停用「安裝後啟動」並說明原因。

### 4.3 選擇規則（`BackendSelector`，純函式，有單元測試）

輸入：devicectl 是否可用與其清單、ios-deploy 是否可用與其清單。輸出：合併後的 `[Device]`，每台帶 `backend`。

1. 兩個 backend 平行列出（ios-deploy 只有在已安裝時才跑；它有 3 秒 timeout）。
2. 依 UDID 合併：
   - 在 devicectl 清單中、`connected`、且有 `installapp` 能力 → **devicectl**。
   - 否則若出現在 ios-deploy 清單中 → **ios-deploy**。
   - 兩邊都有、但 devicectl 那筆沒有 `installapp` 能力，或 iOS 主版本 < 17 → **ios-deploy**（版本條件是社群說法，見第三節）。
3. devicectl 不可用（例如只裝 Command Line Tools）→ 全部走 ios-deploy，並在 log 提示「找不到 devicectl，請安裝 Xcode」。
4. 兩個都不可用 → 錯誤狀態，訊息含「安裝 Xcode（建議）或 `brew install ios-deploy`」。
5. **測試用覆寫**：`defaults write com.tw.AppDeployX ForceBackend ios-deploy` 強制走 ios-deploy（沒有 UI）。這是唯一能在沒有 iOS 16 實機時測 fallback 的方法（見開放問題 4）。
6. DeviceRow 顯示小標籤（devicectl／ios-deploy），方便知道走哪條路。

### 4.4 狀態模型

```swift
enum InstallPhase: Equatable {
    case idle
    case installing(device: String, startedAt: Date)
    case cancelling
    case launching(device: String)
    case succeeded(device: String, at: Date, launch: LaunchOutcome)   // .notRequested / .launched / .failed(DeployError)
    case failed(DeployError, at: Date)
    case cancelled(at: Date)

    var isBusy: Bool { … }   // installing / cancelling / launching
}

enum InstallEvent { case started(device:), cancelRequested, installFinished(Result<Void, DeployError>),
                    launchStarted, launchFinished(Result<Void, DeployError>) }

// 純函式，單元測試覆蓋所有轉移
static func reduce(_ phase: InstallPhase, _ event: InstallEvent, didCancel: Bool, now: Date) -> InstallPhase
```

- `didCancel`：使用者按取消時設為 true。process 結束時**只要 `didCancel == true` 就進 `.cancelled`**，不管 exit code（現在 SIGTERM 會產生 exit 15 被看成失敗）。
- 取消不再立刻把狀態設回 idle（現在 `ContentView.swift:421-424` 的寫法），而是 `.cancelling`，等 process 真的結束。
- `isInstalling` 改成計算屬性 `phase.isBusy`，供既有 UI 使用。
- 開始新的安裝時清掉上一次的結果。

**刷新與選取（P0-5）**
- `refreshDevices()`：`phase.isBusy` 時直接 return；按鈕 `.disabled(isRefreshing || phase.isBusy)`。
- 選取保留：純函式 `nextSelection(previousID:newDevices:) -> String?`：舊 UDID 還在就保留，不在才選第一台，空清單回 nil。`selectedDevice` 改存 `selectedDeviceID`。
- 刷新時不再先清空清單（目前 `:170-171` 會清空），等結果回來再替換，避免畫面閃空。

### 4.5 錯誤模型

```swift
struct DeployError: Error, Equatable {
    enum Kind { case notPaired, developerModeOff, deviceNotInProfile, deviceLocked,
                profileExpired, insufficientSpace, toolMissing, deviceNotFound, unknown }
    let kind: Kind
    let backend: BackendKind?
    let title: String        // 例：「裝置已鎖定」
    let recovery: String     // 例：「請解鎖 iPhone 後再按一次安裝。」
    let raw: String          // 原始錯誤（devicectl 的 domain/code/訊息鏈，或 ios-deploy 輸出末段）
}
```

- `ErrorTranslator.translate(devicectlError:)` 與 `translate(iosDeployOutput:exitStatus:)`：先比對 domain+code（只放實測過的），再比對訊息鏈中的關鍵字串（不分大小寫）。比對不到 → `.unknown`，`title` 用原始 `NSLocalizedDescription`。
- **所有情況都會把 `raw` 寫進 log**，狀態列顯示 `title` + `recovery` + 「顯示 Log」。
- 對應表中每一條在程式註解標 `// verified: <來源>` 或 `// GUESSED`。

---

## 五、逐項計畫

大小：S ≤ 0.25 天、M ≈ 0.5–1 天、L > 1 天。

### 5.0 加入測試 target（S，0.25 天）
- 新增 `AppDeployXTests`（macOS Unit Testing Bundle，Swift Testing），host 為 App。會改 `project.pbxproj`（用 Xcode 新增 target，不手改）。
- 測試指令：`xcodebuild test -project AppDeployX.xcodeproj -scheme AppDeployX -destination 'platform=macOS'`。
- 風險：scheme 目前沒有 commit（沒有 `xcshareddata`），可能要把 scheme 設成 shared 並 commit，才能讓 test action 穩定。已確認本機 Xcode 27.2 有 `Testing.framework`。
- 驗證：一個 smoke test 能跑過。

### 5.1 Backend 抽象 + ios-deploy JSON 化（M，0.75 天）
- 檔案：新增 `Device.swift`、`DeviceBackend.swift`、`ProcessRunner.swift`、`IOSDeployBackend.swift`、`AppState.swift`；`ContentView.swift` 刪除 `AppState`、`parseDevicesFromIOSDeploy`、`parseDevices(from:)`、`makeIOSDeployProcess`（約 −300 行）。
- 這一步先只接 ios-deploy，行為不變，確保重構沒有弄壞東西，再加 devicectl。
- 風險：`AppState` 從 `ObservableObject` 搬檔時 `@Published` 與 MainActor 預設隔離的互動；process 的 `terminationHandler` 在背景 thread。用 `ProcessRunner` 統一處理。
- 測試：`IOSDeployParserTests`（真實 `-c -j` 輸出 fixture，去識別化；多台；Wi‑Fi 被排除；空輸出；壞 JSON 不 crash）。

### 5.2 P0-1 安裝結果狀態 + didCancel（M，0.5 天）
- 檔案：新增 `InstallPhase.swift`；改 `AppState.swift`（install/cancel 流程）、`ContentView.swift`（Install 按鈕下方狀態列：成功綠 `checkmark.circle.fill`＋「已安裝到 <裝置> · HH:mm」、失敗紅 `xmark.octagon.fill`＋原因與下一步、取消灰 `stop.circle`＋「已取消」）。
- Cancel 按鈕改 `role: .cancel` 或 `.destructive`，取消中顯示「取消中…」。
- 風險：取消與 process 正常結束同時發生的競態 → 由 `didCancel` 決定，reducer 測試覆蓋。
- 測試：`InstallPhaseTests`：idle→installing→succeeded；installing→failed；cancelRequested→cancelling→(exit 15)→cancelled；cancelRequested 後 process 剛好 exit 0 → 仍是 cancelled；isBusy 的時機；新安裝清掉上次結果。

### 5.3 P0-2 主要按鈕 + 停用原因（S，0.1 天）
- `ContentView.swift`：`.buttonStyle(.borderedProminent)`、`.controlSize(.large)`、`.keyboardShortcut(.defaultAction)`；按鈕文字含裝置名稱。
- 停用原因由 `AppState.installBlockReason: String?` 提供（純邏輯，可測）：「請先選擇裝置」「請先選擇 .app」「安裝進行中」「此裝置未配對」「此裝置的 Developer Mode 未開啟」（後兩項來自 devicectl 清單資料）。
- 已在本機用 `swiftc -typecheck`（macOS 26 target）確認這些 modifier 可編譯。
- 測試：`installBlockReason` 的各種組合。

### 5.4 P0-3 「選擇…」按鈕（S，0.2 天）
- `ContentView.swift`：拖放區加「選擇…」按鈕，`.fileImporter(isPresented:allowedContentTypes: [.applicationBundle])`（已 typecheck）；文案改成「拖放 .app 到這裡，或按「選擇…」」。
- 順手修 Muse 提到的：拖入非 `.app` 時 `handleDrop` 回傳 false（目前錯誤地回傳 true）。這是一行修正，和這一項同一個情境。
- 風險：`fileImporter` 選到 iOS `.app`（package）時可能被當成資料夾或被視為不可選；實作時實測，必要時改用 `NSOpenPanel` 並設 `treatsFilePackagesAsDirectories = false`。
- 測試：手動（M-15）。

### 5.5 P0-4 Log 可選取與複製（S，0.1 天）
- `ContentView.swift`：log `Text` 加 `.textSelection(.enabled)`；標題列加「複製」按鈕（`doc.on.doc`），寫入 `NSPasteboard.general`。
- 風險：大量 log 時單一 `Text` 可選取的效能（目前上限 20,000 字元，應可接受）。
- 測試：手動（M-16）。

### 5.6 P0-5 刷新鎖定與保留選取（S，0.15 天）
- 見 4.4。改 `AppState.swift`、`ContentView.swift`。
- 測試：`nextSelection` 的單元測試（保留、消失時選第一台、空清單）。

### 5.7 devicectl backend + 選擇規則（L，1–1.25 天）
- 新增 `DevicectlBackend.swift`、`BackendSelector`；改 `AppState` 改用 selector。
- 新增 Device 欄位：`backend`、`pairingState`、`developerModeEnabled: Bool?`，DeviceRow 顯示標籤與警示。
- 風險：
  - 安裝成功 JSON 尚未實測 → 第一次實機安裝時取得 fixture，再補測試。
  - devicectl 第一次執行可能比較慢（CoreDevice 服務啟動）→ 設 `--timeout`，並在 UI 顯示「正在搜尋裝置…」。
  - Apple 將 deprecated 欄位移除 → 只讀 `properties`，已規避。
- 測試：`DevicectlListParserTests`（以本機實際輸出做成去識別化 fixture：模擬器被排除、Wi‑Fi 被排除、unavailable 被排除、developerModeStatus `enabled` 與 `null`、缺欄位不 crash）；`DevicectlResultTests`（實測的 error JSON fixture）；`BackendSelectorTests`（只有 devicectl、只有 ios-deploy、兩邊都有、無 installapp 能力、iOS 16 裝置、兩個都沒有、ForceBackend）。

### 5.8 錯誤翻譯（M，0.75 天）
- 新增 `DeployError.swift`、`ErrorTranslator.swift`；`AppState` 在失敗時使用。對應表見第六節。
- 風險：多數 devicectl 失敗的 code 沒有實測，只能先用字串比對；未知的會落到 `.unknown`，原始輸出仍完整保留，不會比現在差。
- 測試：`ErrorTranslatorTests`，每一列對應表至少一個 fixture（devicectl 的 error JSON、ios-deploy 的輸出片段）；未知錯誤保留 raw；訊息鏈多層時取最內層有意義的那一筆。

### 5.9 安裝後啟動（S，0.3 天）
- 新增 `AppBundleInfo.swift`：讀 `<App>.app/Info.plist`（iOS app 的 Info.plist 在 bundle 根目錄，不在 `Contents/`），用 `PropertyListSerialization` 解析（支援 binary plist），取 `CFBundleIdentifier`，另外取 `CFBundleDisplayName`／`CFBundleName` 備用。不用 `Bundle(url:)`，因為它在 macOS 上處理 iOS bundle 的結果不可靠（推論，未驗證）。
- UI：Install 按鈕旁一個「安裝後啟動」toggle，記在 UserDefaults；ios-deploy 裝置停用並顯示「iOS 16 以下不支援」。
- 流程：安裝成功 → `.launching` → 成功：「已安裝並啟動」；啟動失敗：仍顯示**安裝成功**，另附黃色「啟動失敗：<原因>」（裝置鎖定是最常見的原因）。
- 測試：`AppBundleInfoTests`（XML plist、binary plist、缺 `CFBundleIdentifier`、不存在的路徑）；reducer 的 launching 轉移。

### 5.10 順手修（S，0.1 天）
- `AppDeployX.swift`：`WindowGroup` → `Window("AppDeployX", id: "main")`，並 `.commands { CommandGroup(replacing: .newItem) {} }`（已 typecheck）。注意：`Window` 關閉後 App 不會自動結束，需要時加 `applicationShouldTerminateAfterLastWindowClosed`（請 owner 決定，見開放問題 6）。
- `ContentView.swift:441`、`:449`：移除兩個 `.border(...)`，保留 `Divider`。
- 測試：手動（M-17）。

### 5.11 文件（S，0.25 天）
- `README.md`：需求改為「Xcode（含 devicectl）；ios-deploy 為選用，用於 iOS 16 以下」；新增「團隊內部取得方式」；錯誤訊息說明。
- `CLAUDE.md`：更新架構段落（新檔案、backend、測試指令），修正 parser 描述。
- 本計畫放到 `docs/plans/`。

### 不在 v1.1（留 v1.2）
Muse P1/P2（`NavigationSplitView`、空狀態畫面、選單快捷鍵全套、iOS 圖示、最近清單改版、進度百分比、log 進階、Settings、在地化、無障礙收尾）；Nova 的 .ipa、解除安裝、多裝置、DerivedData 掃描。

---

## 六、錯誤對應表【工程細節】

「依據」欄：**實測**＝本機實際看到；**binary**＝從本機工具的 binary 字串表取得（確定存在，但沒看到它在安裝失敗時實際出現）；**推測**＝沒有證據，需實機確認。

| 類別 | devicectl 判斷 | ios-deploy 判斷 | 顯示給使用者（標題／下一步） |
|---|---|---|---|
| 未配對／未信任 | 安裝前：清單 `pairingState != "paired"`（欄位**實測**，非 paired 的值**推測**）。安裝時：訊息含 "not paired"（**推測**） | "The host is not paired with the device."、"The host is no longer paired with the device."、"The device rejected the pairing attempt."、"The user has not yet responded to the pairing request."（**binary**） | 裝置尚未信任這台 Mac／在 iPhone 上點「信任」，或在 Xcode Device Hub 配對後重新整理 |
| Developer Mode 未開 | 清單 `developerModeStatus` 不是 `enabled`（`enabled` 形狀**實測**，關閉時的形狀**推測**）；訊息 "Developer Mode is turned off"（**binary**，CoreDevice） | 無對應字串（**推測**：iOS 16 以下才走 ios-deploy，而 Developer Mode 是 iOS 16 起才有） | Developer Mode 未開啟／iPhone「設定 > 隱私權與安全性 > 開發者模式」打開，重新開機後再試 |
| 描述檔不含此裝置 | 訊息鏈含 "A valid provisioning profile for this executable was not found" 或 "cannot be installed on this device"（字串**binary**，取自 ios-deploy 的 MobileInstallation 表；devicectl 會不會帶出同一句**推測**） | 同左（**binary**） | 這個 build 的描述檔沒有包含此裝置／把裝置 UDID 加到 profile 後重新 build，或改用含此裝置的 build |
| 裝置鎖定 | 訊息 "the device is locked"（**binary**，CoreDevice）；可選：安裝前查 `device info lockState`（指令**實測存在**，輸出**未實測**） | "The device is locked."、"The device is passcode protected."、"Device is not available until first unlock after boot."（**binary**） | 裝置已鎖定／解鎖後再按安裝 |
| 描述檔過期／簽章失效 | 訊息 "This provisioning profile has expired" 或 "The identity used to sign the executable is no longer valid"（字串**binary**，devicectl 是否帶出**推測**） | 同左（**binary**） | 描述檔或簽章憑證已過期／更新 profile 或憑證後重新 build |
| 空間不足 | 訊息含 "No space"（**推測**） | "No space is available on the device."（**binary**） | 裝置空間不足／清出空間後再試 |
| 找不到裝置 | `com.apple.dt.CoreDeviceError` code `1000`（**實測**） | 輸出含 "Timed out waiting for device"（**推測**） | 找不到裝置／確認 USB 連線後重新整理 |
| 工具不存在 | `xcrun --find devicectl` 失敗 | 兩個已知路徑都不存在（現有邏輯） | 安裝 Xcode（或 `brew install ios-deploy`） |
| 其他 | 其他 | 其他 | 安裝失敗（顯示原始訊息第一行）／查看 Log；原始輸出完整保留 |

- ios-deploy 的錯誤**代碼**（例如 0xe8008015）本次只看到訊息、沒看到代碼對應，所以只用訊息比對；常見說法裡的代碼都屬**推測**，不寫進程式。
- 實機測試時每遇到一種真實錯誤，就把（去識別化的）JSON 或輸出存成 fixture，並把對應列從「推測」改為「實測」。

---

## 七、測試計畫

### 7.1 單元測試（Swift Testing，在 CI 以外由本機 `xcodebuild test` 執行）
| 測試檔 | 內容 | fixture |
|---|---|---|
| `DevicectlListParserTests` | 篩選實機／USB／connected；欄位缺漏；未知 enum 值 | 本機 `list devices` 輸出（去掉 UDID、名稱、序號、ECID、hostname） |
| `DevicectlResultTests` | outcome success/failed；error 的 domain/code/訊息鏈（`{"string":…}` 包裝） | 實測的 code 1000 error JSON；安裝成功 JSON（實機取得後補） |
| `IOSDeployParserTests` | 串接 JSON 物件解析；只取 USB | 本機 `-c -j` 輸出（去識別化） |
| `BackendSelectorTests` | 4.3 的每條規則 | 以程式建構的 Device 清單 |
| `ErrorTranslatorTests` | 第六節每一列 + unknown | 字串與 JSON fixture |
| `InstallPhaseTests` | 4.4 的所有轉移，含取消競態 | — |
| `SelectionTests` | `nextSelection`、`installBlockReason` | — |
| `AppBundleInfoTests` | XML／binary plist、缺 key、不存在 | 測試時動態產生的暫存 `.app` 目錄 |

測試不會呼叫真的 `devicectl` 或 `ios-deploy`；所有外部輸出都走 fixture。

### 7.2 實機手動測試清單
標 ⚠️ 的會改變裝置狀態，**實作時逐項請 owner 同意後才做**。主要測試機：目前 USB 連線的 iPhone（iOS 18.5）。

| # | 項目 | 預期 |
|---|---|---|
| M-1 | 開啟 App 自動刷新 | 只列 USB iPhone，標籤 devicectl；模擬器、Wi‑Fi 裝置不出現 |
| M-2 ⚠️ | 安裝一個正常的 Debug build | 綠色「已安裝」；log 有 devicectl 輸出；**存下成功 JSON 當 fixture** |
| M-3 ⚠️ | 安裝中按取消 | 先「取消中…」再灰色「已取消」，不是紅色失敗 |
| M-4 ⚠️ | 開「安裝後啟動」再安裝 | App 在裝置上啟動，狀態「已安裝並啟動」 |
| M-5 ⚠️ | 裝置鎖定時安裝／啟動 | 「裝置已鎖定」說明 |
| M-6 ⚠️ | 安裝 profile 不含此裝置的 build（需要 owner 提供這種 build） | 「描述檔沒有包含此裝置」 |
| M-7 ⚠️ | 關閉 Developer Mode（需重開機，影響大，**建議跳過**，改用 fixture） | 「Developer Mode 未開啟」，安裝按鈕停用 |
| M-8 | 描述檔過期、空間不足 | 難以重現，只用單元測試（標為未實機驗證） |
| M-9 ⚠️ | 安裝中拔掉 USB | 失敗狀態，原始輸出在 log |
| M-10 ⚠️ | `defaults write com.tw.AppDeployX ForceBackend ios-deploy` 後：刷新、安裝、取消 | 標籤 ios-deploy；結果狀態正確；「安裝後啟動」停用 |
| M-11 | 安裝中 Refresh 按鈕 | 停用 |
| M-12 | 兩台裝置時刷新（需要第二台 USB 裝置） | 原選取保留 |
| M-13 | 未選裝置／未選 App | 按鈕停用並顯示原因 |
| M-14 | Enter 鍵 | 觸發安裝 |
| M-15 | 用「選擇…」選 .app（含鍵盤操作）；拖入非 .app | 選到 App；非 .app 被拒絕 |
| M-16 | 選取 log 一段並 ⌘C；按「複製」 | 剪貼簿內容正確 |
| M-17 | File 選單 | 沒有 New Window；視窗沒有雙重框線 |

**fallback 的測試方式（沒有 iOS 16 以下實機）：** (1) `BackendSelectorTests` 覆蓋「iOS 16 裝置只出現在 ios-deploy 清單」的情境；(2) M-10 用 ForceBackend 在 iOS 18.5 iPhone 上跑 ios-deploy 安裝路徑。**限制：**無法驗證 devicectl 對 iOS 16 實機的真實反應（會不會列出、列出時能力為何），若團隊有舊機請提供。

---

## 八、分支與 commit 順序

**分支建議：** 從 `docs/add-claude-md` 開 `feature/v1.1-devicectl`。理由：v1.1 會更新 `CLAUDE.md`，而 `CLAUDE.md` 只存在於這個分支；從 `main` 開會缺這份文件，之後合併時易衝突。另一個選項是 owner 先把 `docs/add-claude-md` fast-forward 進本機 `main`，再從 `main` 開。兩者都只動本機。

**只做本機 commit，不 push、不開 PR**（owner 規則），除非 owner 另行同意。

| # | commit（英文，沿用 repo 的 gitmoji 風格） | 對應 | 驗證 |
|---|---|---|---|
| 1 | `docs: 📝 Add v1.1 implementation plan` | 計畫進 `docs/plans/` | — |
| 2 | `test: ✅ Add AppDeployXTests target` | 5.0 | smoke test 通過 |
| 3 | `refactor: ♻️ Extract DeviceBackend and ios-deploy JSON parsing` | 5.1，刪 regex 與 `parseDevices(from:)` | 單元測試 + M-1（ios-deploy 路徑仍可列出） |
| 4 | `feat: ✨ Add InstallPhase with explicit result and cancel state` | 5.2 | InstallPhaseTests |
| 5 | `feat: ✨ Improve install button, file chooser and log copy` | 5.3、5.4、5.5 | SelectionTests + M-13～16 |
| 6 | `fix: 🐛 Lock refresh while installing and keep selection` | 5.6 | SelectionTests + M-11、12 |
| 7 | `feat: ✨ Add devicectl backend with ios-deploy fallback` | 5.7 | parser/selector 測試 + M-1～3、M-10 |
| 8 | `feat: ✨ Translate common install errors` | 5.8 | ErrorTranslatorTests + M-5、6、9 |
| 9 | `feat: ✨ Launch app after install` | 5.9 | AppBundleInfoTests + M-4 |
| 10 | `chore: 🔧 Use single window and remove duplicate borders` | 5.10 | M-17 |
| 11 | `docs: 📝 Update README and CLAUDE.md for v1.1` | 5.11 | — |

每個 commit 都要能 build、測試全過。實機測試在 7 之後集中做一次，取得 fixture 後在 8 補測試。

## 九、估計

| 項目 | 天 |
|---|---|
| 5.0 測試 target | 0.25 |
| 5.1 抽象 + ios-deploy JSON | 0.75 |
| 5.2 安裝狀態 | 0.5 |
| 5.3–5.6 P0 UI 與刷新 | 0.55 |
| 5.7 devicectl + 選擇規則 | 1–1.25 |
| 5.8 錯誤翻譯 | 0.75 |
| 5.9 安裝後啟動 | 0.3 |
| 5.10–5.11 順手修與文件 | 0.35 |
| 實機測試與補 fixture | 0.5–1 |
| **合計** | **約 5–5.5 天（4.5–6.5）** |

比 Muse 的 P0（1–1.5 天）多，主要是 devicectl、錯誤翻譯、測試 target 與實機測試。

## 十、開放問題（請 owner 決定）

1. **分支基底**：從 `docs/add-claude-md` 開（建議），還是先把它併進本機 `main` 再開？
2. **Wi‑Fi 裝置**：devicectl 也看得到 Wi‑Fi 配對的裝置。v1.1 要維持「只列 USB」（建議，和現在 `--no-wifi` 一致），還是一起列出？
3. **實機測試同意範圍**：M-2～M-6、M-9、M-10 會在你的 iPhone 上安裝／啟動 App；M-6 需要一個 profile 不含此裝置的 build；M-7（關 Developer Mode、需重開機）建議跳過。哪些可以做？
4. **ForceBackend 隱藏設定**：為了在沒有 iOS 16 實機時測 fallback，加一個只能用 `defaults write` 開的覆寫。可以接受嗎？團隊有沒有 iOS 16 以下的實機？
5. **ios-deploy 的定位**：README 要改成「選用」，App 在沒有 ios-deploy 時不再顯示警告（除非清單中出現需要它的裝置）。同意嗎？
6. **單一視窗後關閉視窗**：要不要關掉最後一個視窗就結束 App？
7. **測試 target 與 shared scheme**：可能需要 commit `xcshareddata/xcschemes/AppDeployX.xcscheme`，可以嗎？

## 十一、未驗證／風險總表
- devicectl 安裝成功 JSON、失敗的巢狀錯誤結構與 code（需實機）。
- devicectl 對 iOS 16 以下實機的行為；Apple 文件沒有寫最低版本。
- `pairingState`、`developerModeStatus` 的非預設值形狀。
- `device info lockState` 的輸出（沒有對裝置執行）。
- ios-deploy `-j` 安裝事件格式。
- `fileImporter` 對 iOS `.app` package 的實際行為。
- 未公證 App 在 macOS 27 上的 Gatekeeper 提示。
- 本次**沒有** build 整個專案（只對 SwiftUI API 做了 `swiftc -typecheck`）；Muse 在 T34 已確認目前專案可以 build。
