# AppDeployX v1.2 實作計畫：一次裝到多支手機

- 檔名：`docs/plans/2026-12-11-appdeployx-v1-2-batch-install-plan.md`
- 撰寫：Builder，2026-12-11（Asia/Taipei）。
- 狀態：**owner 已於 2026-12-11 核准，實作中**（分支 `feature/v1.2-batch-install`，完成後 push 並開 PR 到 `main`；不 merge、不打 tag、不 release）。第九節的問題已決定，見「〇、owner 決定（最終版）」；與本文其他段落衝突時以第〇節為準。
- 依據：Nova 產品分析（T37-a）、Muse 互動設計（T37-b）、`main` 4c97375 的原始碼、v1.1 計畫，以及本機唯讀檢查（見第三節）。

---

## 〇、owner 決定（最終版，2026-12-11）

1. **描述檔（provisioning profile）檢查**與 **FSEvents 新 build 偵測**都放在 v1.2（第六節第 10、12 項不移到 v1.2.x）。
2. **群組與 app 的關係：自動記住**（以 bundle id 為鍵）。用某個群組裝某個 app 後就記住；下次選到該 app，自動勾好該群組在線的成員，使用者可隨時改勾。一個 bundle id 只屬於一個群組，後來的覆蓋前面的。
3. **預檢失敗：略過那支**，不擋整批；提供「仍要安裝」覆寫。
4. **最近 build 清單：所有專案中最近的 10 個**（依 build 時間新到舊）。
5. **新 build 提示：只針對目前所選 app 的 bundle id**。
6. **絕不自動安裝**（沒有任何自動安裝的設定）。
7. **Spike 範圍**：只用 owner 自己的兩支 USB iPhone（以下稱 USB 手機 A／B）和 PhotoKitExample；做 S1、S2（跑 2 次）、S5。**S3（需要第三支）不做；S4（Wi-Fi）不核准，任何 Wi-Fi 安裝都不做。**
8. **完成後**：push `feature/v1.2-batch-install`（一般 push，不 force）並開 PR 到 `main`；不 merge、不打 tag、不 release。版本號依第七節第 14 步改為 1.2.0 (3)。
9. **實機驗收**（第八節）每一項執行前都要先問 owner，說明用哪支手機（USB 手機 A／B）、做什麼。UDID 與裝置名稱不得寫入檔案、commit、PR、記憶或報告。

---

## 一、給 owner 的摘要（先讀這段就好）

**目標：** Xcode build 一次，勾好 2–3 支手機，按一下全部裝好，並且一眼看出哪支成功、哪支失敗、下一步做什麼。

**v1.2 會做的事：**
1. **勾選多支手機，一次安裝。** 每支各跑各的，同時進行（預設最多 3 支，spike 後再定）。可以取消單支或全部。沒就緒的手機（未信任、Developer Mode 關閉、iOS 太舊……）**會略過，不會擋住整批**。
2. **整批結果表。** 每支一列：狀態、原因、下一步、重試。上方有總結（「3/3 已安裝 · 0:12」），相同的錯誤只講一次，可以「只重試失敗的」「全部啟動」「複製摘要」。Log 每行前面標裝置名稱，可以只看某一支。
3. **記住上一批，「再裝一次 ⌘R」。** 改完程式、build 完，回到 AppDeployX 按 ⌘R。
4. **具名群組**（例如「iPair 測試機」「PhotoKit 測試機」）。群組會記得**它常用在哪個 app**：選到那個 app，就自動勾好那組手機。沒連上的成員會灰色顯示「不在線」。
5. **自動找出最近的 Xcode 裝置 build**（你的新需求）。畫面上列出 DerivedData 裡最近 build 的 `.app`，新的在上面，顯示 app 名稱、版本 (build)、Debug/Release、專案名稱、build 時間，點一下就選好。Xcode build 完會出現「偵測到新 build ［安裝到上一批］」的提示——**只提示，絕不自動安裝**。
6. **安裝前檢查**：iOS 版本是否低於 app 的最低版本、iPhone-only 的 app 是否遇到 iPad、手機是否在描述檔（provisioning profile）裡。有問題的那支在按安裝前就標出來並略過。
7. **顯示所選 app 的版本與 build 時間**，整批裝完時發通知（視窗不在前景時）。
8. **新版面**：左側欄放群組和裝置，右邊是 app 與批次結果，log 收進可以展開的底部抽屜。

**預估：** 約 **12–14 個工作天**（含測試，不含 owner 實機驗證的等待時間）。若要縮短，可以把「描述檔檢查」和「FSEvents 自動偵測」移到 v1.2.x，約省 2 天。

**動工前要你做（step 0）：** 一個 15–30 分鐘的實機 spike：用終端機同時裝 PhotoKitExample 到 2–3 支 USB 手機（Wi-Fi 那支看你允不允許）。每一次執行我們都會先問你。指令在第五節。

**要你回答的問題在第九節**（最重要：群組跟 app 怎麼綁、spike 用哪幾支手機）。

---

## 二、owner 的需求與回答（2026-12-11）

- 初衷：Xcode build 一次，直接裝到多支測試手機；不要每支 build-and-run，也不走 TestFlight／Firebase。
- 一輪通常 **2–3 支**。
- **主要 USB，也會用 Wi-Fi。**
- 裝的是 **Xcode Debug `.app`**，不需要 `.ipa`。
- 有不同專案，可能各有不同的測試機群組 → 需要具名群組，可能和專案／app 綁定。
- 新需求：自動抓最近 Xcode 編譯出來的 `.app` 顯示在畫面上，不用自己去 Build 資料夾找。

---

## 三、現況與本機唯讀驗證【工程細節】

### 3.1 程式碼現況（`main` 4c97375，已讀）
- 單選：`AppState.selectedDeviceID: String?`（AppState.swift:14）；單一 `phase: InstallPhase`（:29）、單一 `installTask`（:45）、單一 `activeInstallDevice`（:31）。
- `InstallPhase.reduce` 是純函式（InstallPhase.swift:44），**可以每支裝置各跑一份，不用改**。
- `ProcessRunner.run` 在呼叫它的 `Task` 被取消時會 terminate 子程序（ProcessRunner.swift:72-74）→ 每支裝置一個 `Task`，就能「取消單支」。
- `DevicectlBackend.runWithJSON` 每次用 UUID 命名的暫存 JSON（DevicectlBackend.swift:83-85）→ 並行呼叫不會互相覆寫。
- `AppBundleInfo` 只讀 bundle id 和名稱（AppBundleInfo.swift:18-25）。
- `Device` 沒有裝置類型（iPhone／iPad）；`DevicectlBackend.device(from:)` 沒讀 `hardware.deviceType`，但測試 fixture 裡有這個欄位（devicectl-list-devices.json:30）。
- 版面是 `HStack` + 固定 200pt 的 log（ContentView.swift:20-42），不是 `NavigationSplitView`。
- 刷新在安裝中會被鎖住（AppState.swift:194）。

### 3.2 本機唯讀檢查（2026-12-11，這台 Mac）
| 項目 | 結果 |
|---|---|
| Xcode | 27.2（27B48）；devicectl 651.31 |
| 自訂 DerivedData 位置 | `defaults read com.apple.dt.Xcode IDECustomDerivedDataLocation` → **沒有設定**，用預設 `~/Library/Developer/Xcode/DerivedData`。`IDEBuildLocationStyle = Unique` |
| DerivedData 規模 | 116 個資料夾，43 GB |
| 裝置 build 位置 | **`<DerivedData>/<專案>-<hash>/Build/Products/<Configuration>-iphoneos/<App>.app`**（Xcode 27.2 仍是這個結構）。找到 7 個裝置 build（Debug-iphoneos ×6、`release-iphoneos` ×1，configuration 名稱可能是小寫自訂名） |
| 掃描速度 | 用萬用字元只展開這一層，116 個資料夾約 **0.015 秒**；不需要遞迴走整個 43 GB |
| 專案名稱來源 | 每個 DerivedData 資料夾有 `info.plist`，含 `WorkspacePath`（`.xcworkspace`／`.xcodeproj` 路徑）和 `LastAccessedDate` |
| build 時間 | 同一個 `.app`：`Info.plist` 修改時間 11:00，但 `.app` 資料夾和 `_CodeSignature/CodeResources` 都是 11:58 → **Info.plist 的時間不可靠**（沒變時 Xcode 不重寫），**用 `_CodeSignature/CodeResources` 的修改時間當 build 完成時間**（簽章是最後一步） |
| Info.plist 欄位 | `MinimumOSVersion`（例：15.0）、`UIDeviceFamily`（例：[1,2]）、`CFBundleShortVersionString`、`CFBundleVersion`、`DTPlatformName = iphoneos` 都讀得到 |
| 描述檔 | `security cms -D -i <app>/embedded.mobileprovision` 可解出 plist：`ProvisionedDevices`、`ExpirationDate`、`Entitlements.get-task-allow`。**目前接著的 USB 手機，devicectl 給的 `hardware.udid` 和描述檔內的 UDID 格式一致、可直接比對**（只印 true/false，沒輸出 UDID） |
| 目前連線的手機（只看類型，未記 UDID） | USB iPhone ×2（iOS 18.5、27.2.1），Wi-Fi 隨需連線 iPhone ×3。依 v1.1 紀錄，Wi-Fi 那幾支和第二支 USB 可能是其他同事的 → spike 前要 owner 指定 |
| spike 用 app | PhotoKitExample.app（Debug-iphoneos，21 MB，MinimumOSVersion 15.0，描述檔到 2027-08-03，`codesign -v` 通過） |
| devicectl 安裝 | `device install app` 一次只接受一個 `--device` → 並行＝同時跑多個 devicectl 程序 |

v1.1 實測：USB iPhone（iOS 18.5）裝一次約 2.4 秒。所以對 USB 來說，並行省的是「人一支一支按」的時間，等待時間本來就短；Wi-Fi 才會長。

---

## 四、架構與狀態變更【工程細節】

### 4.1 原則
- `InstallPhase` 和 `InstallPhase.reduce` **不改**；每支裝置一份。
- 新的規則都寫成 `nonisolated` 純型別，單元測試不需要裝置（沿用 v1.1 的作法）。
- 不加外部套件。檔案放在 `AppDeployX/Sources/` 底下（synchronized group 自動加入，不用改 pbxproj）。
- `AppState` 已 371 行，批次、群組、build 掃描分到 `AppState+Batch.swift` 等 extension 檔，避免一個檔案繼續長大；不另外做巢狀 `ObservableObject`（SwiftUI 不會傳遞巢狀物件的變更）。

### 4.2 狀態模型
```swift
// Model/BatchModels.swift（純）
nonisolated enum JobState: Equatable, Sendable {
    case queued                    // 排隊中
    case skipped(reason: String)   // 安裝前就略過（未就緒、預檢不過）
    case active(InstallPhase)      // 進行中或結束；沿用 v1.1 狀態機
}
nonisolated struct DeviceJob: Identifiable, Equatable, Sendable {
    let device: Device             // 開始時的快照；刷新不影響進行中的批次
    var state: JobState
    var didCancel: Bool
    var id: String { device.id }
}
nonisolated struct BatchRun: Equatable, Sendable {
    let id: UUID
    let appURL: URL
    let app: AppBundleInfo
    let startedAt: Date
    var jobs: [DeviceJob]
    var isBusy: Bool       // 任一 job 是 queued 或 phase.isBusy
    var summary: BatchSummary   // 計算屬性
}
nonisolated struct BatchSummary: Equatable, Sendable {
    var succeeded, failed, skipped, cancelled, running: Int
    var mergedErrors: [(error: DeployError, deviceNames: [String])]  // 依 kind + title 合併
}
```
`AppState` 的變更：
| v1.1 | v1.2 |
|---|---|
| `selectedDeviceID: String?` | `checkedDeviceIDs: Set<String>`（持久化） |
| `phase`、`installTask`、`didCancel`、`activeInstallDevice` | `batch: BatchRun?`、`jobTasks: [String: Task<Void, Never>]` |
| `installBlockReason` | `BatchPlanner.plan(...)` 給出「要裝的、要略過的（含原因）、整批停用原因」 |
| `logText: String` | `logLines: [LogLine]`（`deviceID?`、`text`；上限 2,000 行），顯示時依篩選組成文字 |
| — | `groups: [DeviceGroup]`、`lastBatch: LastBatch?`、`recentBuilds: [BuildCandidate]`、`newBuildBanner: BuildCandidate?` |

### 4.3 批次引擎
- `BatchPlanner.plan(checked:devices:app:profile:isBusy:)`（純）：沿用 `InstallGate.deviceBlockReason`，再加 `Preflight` 的結果 → 每支是 `.queued` 或 `.skipped(reason)`。全部都被略過時，安裝按鈕停用並說明原因。
- 執行：`installBatch()` 為每個 queued job 開一個 `Task`，用一個簡單的 `AsyncLimiter`（actor，計數＋continuation 佇列）限制同時數：
  - 預設 **3**（涵蓋 owner 的 2–3 支）；隱藏設定 `defaults write com.tw.AppDeployX MaxConcurrentInstalls <n>`。spike 後再定預設值。
  - **ios-deploy 的裝置彼此之間一次只跑 1 支**（ios-deploy 並行沒驗證過，保守處理）。
- 每個 job 的流程跟 v1.1 `installApp()` 一樣（安裝 → 若勾「安裝後啟動」就啟動），只是事件送到 `batch.jobs[i]`：`jobs[i].state = .active(InstallPhase.reduce(phase, event, didCancel: jobs[i].didCancel, now:))`。
- 取消單支：queued → 直接變 `.active(.cancelled)`；進行中 → `didCancel = true`、`.cancelRequested`、`jobTasks[id]?.cancel()`。全部取消＝對每支做一次。
- 刷新裝置在批次進行中仍鎖住（跟 v1.1 一樣），但**勾選可以改，只影響下一批**。
- Log：每支裝置的 `LogSink` 自動加前綴 `[iPhone 15] `，並記 `deviceID` 供篩選。

### 4.4 群組與 app 的關係（建議，需 owner 確認，見第九節 Q1）
```swift
nonisolated struct DeviceGroup: Codable, Identifiable, Equatable, Sendable {
    var id: UUID
    var name: String
    var members: [Member]           // UDID + 最後看到的名稱、類型（不在線時顯示用）
    var bundleIDs: Set<String>      // 跟這個群組綁定的 app
}
```
- **建議作法：自動記住、可手動改。** 每次用某個群組裝某個 app，就把那個 bundle id 記到該群組（同一個 bundle id 只屬於一個群組，後來的覆蓋前面的）。選到 app 時，若有綁定的群組，就**自動勾好該群組在線的成員**，畫面寫「已套用群組：iPair 測試機」，可以隨時改勾。
- 沒有群組時，退而記住「這個 bundle id 上次勾的手機」（`lastTargetsByBundleID`），一樣自動勾好。
- 群組操作：從目前勾選建立、以目前勾選更新、重新命名、刪除；右鍵選單即可，不做獨立編輯器。
- 存在本機 `UserDefaults`（JSON 編碼）。UDID 只存在 owner 自己 Mac 的偏好設定，不進 repo、log 匯出摘要不帶 UDID。

### 4.5 最近的 Xcode build（新需求）
- `BuildScanner`（純邏輯＋注入的檔案系統讀取，便於測試）：
  - 搜尋根目錄：預設 DerivedData；若 `IDECustomDerivedDataLocation` 有設定且可讀就加入；另提供「加入搜尋資料夾…」給自訂 build 位置（例如專案內的 `build/`）。
  - 只展開固定深度：`<root>/*/Build/Products/*-iphoneos/*.app`，不遞迴（本機實測 0.015 秒）。
  - 每個候選讀：`Info.plist`（名稱、bundle id、版本、build、MinimumOSVersion、UIDeviceFamily）、`_CodeSignature/CodeResources` 的修改時間（build 時間）、上一層資料夾名稱去掉 `-iphoneos`（configuration）、DerivedData 資料夾 `info.plist` 的 `WorkspacePath`（專案名稱）。
  - 半成品判斷：沒有 `_CodeSignature/CodeResources`、或 Info.plist 讀不到、或最後修改時間在 **3 秒內** → 不列出（下一次掃描再看）。
  - 排序：build 時間新到舊；預設只列最近 10 個（「顯示全部」可展開）。
- 更新時機：開 app 時、按「重新掃描」、app 回到前景時；**選配**用 FSEvents 監看搜尋根目錄（latency 2 秒，只處理路徑含 `/Build/Products/` 且以 `-iphoneos/<x>.app/…` 結尾的事件，再做一次固定深度掃描）。
- 新 build 提示：偵測到比目前所選 app 更新、且 bundle id 相同（或同一路徑被重 build）的穩定 build →「偵測到新 build：iPair 9.2.2 (1430) · 剛剛 ［安裝到上一批（3 支）］［改選它］［忽略］」。**沒有任何自動安裝的設定。**

### 4.6 安裝前檢查（`Preflight`，純）
| 檢查 | 資料來源 | 結果 |
|---|---|---|
| iOS 版本 < `MinimumOSVersion` | `Device.osVersion` vs Info.plist | 略過：「需要 iOS 17.0，此裝置 16.7」 |
| 裝置類型不符 | `Device.deviceType`（新增，讀 devicectl `hardware.deviceType`）vs `UIDeviceFamily`（1=iPhone、2=iPad） | 略過：「這個 app 只支援 iPhone」 |
| UDID 不在描述檔 | `embedded.mobileprovision` 的 `ProvisionedDevices` | 略過：「不在描述檔內，把這支加進 Apple Developer 後重新 build」 |
- 描述檔沒有 `ProvisionedDevices` 或 `ProvisionsAllDevices = true`（企業版）→ **跳過這項檢查，不顯示錯誤**。讀不到描述檔 → 跳過並在 log 記一行。
- ios-deploy 列出的裝置沒有 deviceType → 類型檢查跳過。
- 檢查失敗只「略過那支」，不擋整批；owner 可以按「仍要安裝」強制裝（避免誤判擋住人）。

---

## 五、Step 0：並行安裝 spike（會改變裝置，**每次執行前都要 owner 同意**）

**目的：** 確認同時跑多個 `devicectl device install app` 是否穩定、是否真的同時進行（或 CoreDevice 內部排隊），決定預設並行數，以及 Wi-Fi 能不能放進同一批。

**範圍：** 只用 owner 自己的手機，由 owner 指定哪幾支。會覆蓋手機上已安裝的 PhotoKitExample（app 資料通常保留，但沒在本專案驗證過）。不做解除安裝、不做啟動（S4 除外，選配）。

**準備（唯讀，不需同意）：**
```bash
APP="$(echo ~/Library/Developer/Xcode/DerivedData/SFPhotoKitExample-*/Build/Products/Debug-iphoneos/PhotoKitExample.app)"
OUT="$(mktemp -d)"
xcrun devicectl list devices            # owner 從清單指定 A、B（USB）、C（第三支 USB，可選）、W（Wi-Fi，可選）
A='<owner 指定的 USB 手機 1 的 UDID>'; B='<USB 手機 2>'; C='<USB 手機 3，可選>'; W='<Wi-Fi 手機，可選>'
```
UDID 只放在 owner 終端機的變數裡，不寫進任何文件、commit 或訊息。

**S1 基準：一支一支裝（需同意）**
```bash
for D in "$A" "$B"; do
  /usr/bin/time -p xcrun devicectl device install app --device "$D" "$APP" \
    --json-output "$OUT/seq-$D.json" > "$OUT/seq-$D.log" 2>&1
  echo "exit=$?"
done
```

**S2 兩支 USB 同時（需同意）；建議連跑 2 次**
```bash
T0=$(date +%s)
for D in "$A" "$B"; do
  ( s=$(date +%s); xcrun devicectl device install app --device "$D" "$APP" \
      --json-output "$OUT/par2-$D.json" > "$OUT/par2-$D.log" 2>&1
    echo "$D exit=$? took=$(( $(date +%s) - s ))s" ) &
done
wait; echo "total=$(( $(date +%s) - T0 ))s"
```

**S3 三支 USB 同時（有第三支才做，需同意）：** 同 S2，迴圈換成 `"$A" "$B" "$C"`，檔名用 `par3-`。

**S4 USB + Wi-Fi 混合（owner 允許 Wi-Fi 才做，需同意）**
```bash
xcrun devicectl device info details --device "$W" --timeout 20 --json-output "$OUT/w-details.json" > /dev/null 2>&1; echo "connect exit=$?"
T0=$(date +%s)
( s=$(date +%s); xcrun devicectl device install app --device "$A" "$APP" --json-output "$OUT/mix-A.json" > "$OUT/mix-A.log" 2>&1; echo "A exit=$? took=$(( $(date +%s) - s ))s" ) &
( s=$(date +%s); xcrun devicectl device install app --device "$W" "$APP" --timeout 600 --json-output "$OUT/mix-W.json" > "$OUT/mix-W.log" 2>&1; echo "W exit=$? took=$(( $(date +%s) - s ))s" ) &
wait; echo "total=$(( $(date +%s) - T0 ))s"
```
（第一行只是先開連線，等同 v1.1 的 Wi-Fi 前置連線，不會改變裝置。）

**S5 選配：同時啟動（需同意）**
```bash
for D in "$A" "$B"; do
  xcrun devicectl device process launch --device "$D" --terminate-existing com.sunfun.PhotoKitExample \
    --json-output "$OUT/launch-$D.json" > /dev/null 2>&1 & 
done; wait
```

**結果判讀（唯讀）：**
```bash
for f in "$OUT"/*.json; do printf '%s ' "$(basename "$f" | sed -E 's/-[0-9A-F-]{20,}/-<dev>/')"; plutil -extract info.outcome raw "$f" 2>/dev/null || echo "no-outcome"; done
/bin/rm -rf "$OUT"   # 看完後清掉暫存（只含 JSON 和 log）
```

**判定規則：**
- S2 每支都 `success`，且 total 明顯小於 S1 兩支相加 → 預設並行 3。
- S2 total ≈ S1 相加（內部排隊）但都成功 → 仍可並行（省的是人工操作），預設 3。
- 任何一支並行時失敗、但一支一支裝會成功 → 預設並行 1（序列），保留隱藏設定，並記錄錯誤 JSON 做成 fixture（去識別化）。
- S4 Wi-Fi 失敗 → Wi-Fi 裝置在批次中排在 USB 後面、單獨跑（並行 1），UI 標示「較慢」。

**預估：** owner 在場 15–30 分鐘。

### 5.1 Spike 結果（2026-12-11，owner 核准；USB 手機 A＝iOS 18.5、USB 手機 B＝iOS 27.2.1；PhotoKitExample Debug-iphoneos）

執行方式：跟上面的指令相同（`xcrun devicectl device install app … --json-output`），UDID 只放在 shell 變數，JSON 看完即刪。安裝前先確認兩支都在 app 的描述檔內（只印 true/false）。S3（第三支）與 S4（Wi-Fi）**沒有做**（第〇節第 7 點）。

| 測試 | A | B | 總時間 | 結果 |
|---|---|---|---|---|
| S1 循序（只有 A，兩次，B 尚未接上） | 2.38 s／1.84 s | — | — | success ×2 |
| S1 循序 A → B | 1.99 s | 2.45 s | **4.61 s** | success ×2 |
| S2 同時，第 1 次 | 1.89 s | 2.93 s | **3.05 s** | success ×2 |
| S2 同時，第 2 次 | 2.93 s | 1.44 s | **3.05 s** | success ×2 |
| S5 同時啟動（`--terminate-existing`） | 0.40 s | 0.48 s | 0.58 s | success ×2 |

所有 JSON 都是 `info.outcome = success`、沒有 `error` 物件，exit code 都是 0。

**判讀：** 兩支同時安裝穩定（2 次 × 2 支都成功），而且真的有重疊：總時間 3.05 s，比循序的 4.61 s 少約 34%。個別時間變長（最長 2.93 s），表示 CoreDevice 內部有部分競爭，但不是完全排隊。

**並行上限：預設 3**（依本節「判定規則」第一條：S2 都成功且總時間明顯小於 S1）。理由：owner 一輪通常 2–3 支，3 可以讓整批一次跑完；2 支同時已實測穩定。**3 支同時沒有實測**（沒有第三支 USB），所以保留隱藏設定 `defaults write com.tw.AppDeployX MaxConcurrentInstalls <n>`，遇到問題可以改成 2 或 1。ios-deploy 裝置與 Wi-Fi 裝置各自一次只跑 1 支（並行沒驗證過）。

---

## 六、逐項計畫（大小、檔案、風險、測試）

大小：S ≤ 0.5 天、M 0.5–1.5 天、L > 1.5 天。

| # | 項目 | 版本 | 大小／天 | 主要檔案 | 風險 | 測試 |
|---|---|---|---|---|---|---|
| 1 | Model 擴充：`Device.deviceType`；`AppBundleInfo` 加版本、build、MinimumOSVersion、UIDeviceFamily、build 時間 | v1.2 | S 0.5 | `Model/Device.swift`、`Model/AppBundleInfo.swift`、`Backend/DevicectlBackend.swift` | 低 | DevicectlParserTests 加 deviceType；AppBundleInfoTests 用暫存目錄造 `.app`（含／缺欄位、build 時間取 CodeResources） |
| 2 | `Preflight`（MinOS、裝置類型） | v1.2 | S 0.5 | `Model/Preflight.swift` | 版本字串比較（"17" vs "17.0.1"） | 版本比較表格測試；iPad-only／iPhone-only／缺欄位時不擋 |
| 3 | 批次模型：`JobState`、`DeviceJob`、`BatchRun`、`BatchSummary`（含錯誤合併）、`BatchPlanner` | v1.2 | M 1.0 | `Model/BatchModels.swift`、`Model/BatchPlanner.swift`、`Model/InstallGate.swift`（`nextSelection` 改成勾選集合） | 低（純） | 略過規則、全部略過時的停用原因、合併錯誤（同 kind+title 合一則）、摘要計數、取消 queued 的 job |
| 4 | 批次引擎：並行上限、ios-deploy 序列、取消單支／全部、log 前綴與 `logLines` | v1.2 | L 1.75 | `AppState+Batch.swift`、`Backend/AsyncLimiter.swift`、`AppState.swift` | **最高**：並行與取消的競態；spike 結果可能改預設 | 用 `FakeBackend`（可設延遲、失敗、記錄同時數）測：同時數不超過上限、ios-deploy 不並行、取消單支不影響其他、取消後一律 `.cancelled`（沿用 v1.1 規則）、啟動失敗不算安裝失敗 |
| 5 | 版面：`NavigationSplitView`、側欄（群組＋裝置 checkbox）、app 卡片、log 抽屜（可篩選）；鍵盤與 VoiceOver | v1.2 | L 2.0 | `ContentView.swift` 拆成 `Views/SidebarView.swift`、`Views/DeviceRow.swift`、`Views/AppCardView.swift`、`Views/LogDrawer.swift` | UI 改動大、沒有 UI 自動化測試 | 純邏輯（篩選、勾選快捷鍵對應）單元測試；UI 由 owner 手動驗收清單（第八節） |
| 6 | 批次結果表：每支狀態／原因／下一步／重試、摘要列、只重試失敗的、全部啟動、複製摘要 | v1.2 | M 1.25 | `Views/BatchResultView.swift`、`AppState+Batch.swift`、`Model/BatchSummary+Text.swift` | 低 | 摘要文字格式（不含 UDID）、「重試失敗的」只挑 `.failed`、「全部啟動」只挑成功且 backend 支援啟動的 |
| 7 | 記住上一批＋「再裝一次 ⌘R」 | v1.2 | S 0.5 | `Model/LastBatch.swift`、`AppState+Batch.swift` | app 路徑已不存在 | 編解碼、路徑失效時停用並說明 |
| 8 | 具名群組＋與 bundle id 綁定 | v1.2 | M 1.25 | `Model/DeviceGroup.swift`、`Persistence/GroupStore.swift`、`Views/SidebarView.swift` | 綁定規則要 owner 確認（Q1） | 建立／更新／改名／刪除；bundle id 只屬一個群組；選 app 時套用群組只勾在線成員；不在線成員保留 |
| 9 | 最近的 Xcode build 清單（掃描＋選取） | v1.2 | M 1.25 | `Builds/BuildScanner.swift`、`Builds/BuildCandidate.swift`、`Views/RecentBuildsView.swift` | 自訂 DerivedData 的偏好鍵名沒驗證（本機沒設定） | 用暫存目錄造 DerivedData 結構：排序、configuration 名稱（含小寫自訂）、略過 simulator、半成品（缺 CodeResources、3 秒內修改）、缺 WorkspacePath 時用資料夾名稱 |
| 10 | FSEvents 監看＋新 build 提示 | v1.2（owner 決定） | M 1.0 | `Builds/BuildWatcher.swift`、`Views/AppCardView.swift` | FSEvents 事件量（Xcode build 時很多）、穩定判斷的時間差 | 事件路徑過濾為純函式測試；「是否該提示」規則測試（同 bundle id 且較新、忽略後同一 build 不再提示）；實際監看靠手動驗收 |
| 11 | 完成通知＋Dock 標記 | v1.2 | S 0.5 | `AppState+Batch.swift`、`AppDeployX.swift` | 第一次會跳通知權限；硬化執行環境下的通知行為沒驗證 | 通知文字純函式測試；只在視窗非前景時發 |
| 12 | 描述檔 UDID 預檢 | v1.2（owner 決定） | M 1.0 | `Model/ProvisioningProfile.swift`、`Backend/ProfileReader.swift`（`security cms -D` 經 `ProcessRunner`） | 舊裝置 40 字元 UDID 沒驗證；企業／App Store 描述檔要跳過 | 去識別化的描述檔 plist fixture（假 UDID）：在清單內／不在／ProvisionsAllDevices／缺欄位／過期 |
| 13 | 文件與版本：README、CLAUDE.md、`docs/release-notes/1.2.0.md`、版本 1.2.0 (3) | v1.2 | S 0.5 | 同左、`project.pbxproj` | 低 | `xcodebuild test` 全過 |

**合計：** 約 13 天（第 12 項移出則約 12 天）。加上 spike、owner 驗收和修正，日曆時間抓 **12–14 個工作天**。若再把第 10 項移到 v1.2.x，約 11 天。

不在 v1.2：`.ipa`、新 build 自動安裝、解除安裝／clean install、安裝百分比、每支已安裝版本、Xcode post-action／URL scheme、團隊共用群組。

---

## 七、Commit 順序（新分支，只做本機 commit）

- 從 `main` 4c97375 開 `feature/v1.2-batch-install`，**用獨立的 git worktree**，不切換 owner 目前在 `feature/v1.1-devicectl` 的工作目錄。
- 每個 commit 都要 `xcodebuild test` 通過；不 push、不開 PR、不打 tag，除非 owner 另外指示。
- commit 訊息沿用 repo 慣例（英文、gitmoji 前綴）。

1. `docs: 📝 Add v1.2 implementation plan`
2. `feat: ✨ Read device type and app version, minimum iOS and build time`（#1）
3. `feat: ✨ Add preflight checks for minimum iOS and device family`（#2）
4. `feat: ✨ Add batch install model and planner`（#3）
5. `feat: ✨ Install to several devices at once with a concurrency limit`（#4，此時 UI 仍是舊版，但可勾選多支；確保每一步都能 build）
6. `refactor: ♻️ Move to NavigationSplitView with sidebar and log drawer`（#5）
7. `feat: ✨ Show batch results with retry failed, launch all and copy summary`（#6）
8. `feat: ✨ Remember the last batch and reinstall with Command-R`（#7）
9. `feat: ✨ Add named device groups tied to apps`（#8）
10. `feat: ✨ List recent Xcode device builds from DerivedData`（#9）
11. `feat: ✨ Watch for new builds and offer to install to the last batch`（#10）
12. `feat: ✨ Notify when a batch finishes`（#11）
13. `feat: ✨ Check the provisioning profile before installing`（#12，可能移到 v1.2.x）
14. `chore: 🔖 Bump version to 1.2.0 (build 3)` + `docs: 📝 Update README, CLAUDE.md and 1.2.0 release notes`（#13）

---

## 八、驗證計畫

**自動（每個 commit）：** `xcodebuild test -project AppDeployX.xcodeproj -scheme AppDeployX -destination 'platform=macOS'`。所有新邏輯都有不需裝置的單元測試；fixture 去識別化，不含 UDID。

**實機驗收（完成後，每一項都先問 owner，並說明用哪支、USB 或 Wi-Fi）：**
1. 勾 2 支 USB，一次安裝，兩支都成功，摘要正確。
2. 3 支（若有），其中 1 支故意不就緒（例如 Developer Mode 關閉或拔掉），確認被略過、其他照裝。
3. 安裝中取消單支、取消全部。（USB 安裝約 2 秒，取消可能來不及；v1.1 已接受「取消優先」的顯示規則。）
4. 只重試失敗的、全部啟動、⌘R 再裝一次。
5. Wi-Fi 1 支（owner 允許才做）。
6. Xcode 重新 build 一次 → 確認新 build 提示出現、build 完成前不提示、按提示才安裝。

**手動 UI 驗收清單（owner 或由 Builder 截圖說明）：** 鍵盤操作（↑↓、空白鍵、⌘A、⇧⌘A、↩、⌘R、⌘.）、VoiceOver 朗讀一列、log 篩選、群組建立／套用、最近 build 清單、空狀態與全部略過的停用原因。

---

## 九、要 owner 決定的問題

1. **群組跟 app 怎麼綁？** 建議：用某群組裝某 app 後**自動記住**，下次選到那個 app 就自動勾好那組（可隨時改）。另一種：只有你在群組上手動「綁定此 app」才會自動勾。
2. **spike 用哪幾支手機？** 目前 USB 接著 2 支 iPhone（iOS 18.5、27.2.1）；依 v1.1 紀錄其中可能有同事的手機。請指定 2–3 支你自己的 USB 手機，以及 Wi-Fi 那支要不要測。
3. **spike 用 PhotoKitExample 可以嗎？** 會覆蓋手機上的這個 app。
4. **預檢失敗時「略過」還是只「警告」？** 建議：略過，但提供「仍要安裝」。
5. **描述檔檢查和 FSEvents 自動偵測，要放 v1.2 還是 v1.2.x？** 都放 v1.2 約 13 天；兩個都移出約 11 天（最近 build 清單仍可用「重新掃描」）。
6. **最近 build 清單要列多少？** 建議：所有專案的最近 10 個，可展開全部；另一種是只列「跟目前群組綁定的 app」。
7. **新 build 提示的範圍：** 建議只在「和目前選的 app 相同 bundle id」的新 build 出現時提示；要不要其他專案的新 build 也提示？
8. **完成後要不要開 PR？** 預設只做本機 commit，跟 v1.1 一樣。

---

## 十、沒有驗證的事

- **同時跑多個 devicectl 安裝是否穩定、是否真的並行**：要靠 step 0 spike。
- **Wi-Fi 安裝在實機上仍沒驗證過**（v1.1 起就是）；多支 Wi-Fi 同時更不確定。
- **ios-deploy 能不能並行**：沒驗證，計畫中保守地讓它一次一支。
- **Xcode 自訂 DerivedData 位置的偏好鍵名**（`IDECustomDerivedDataLocation`）：本機沒有設定，鍵名和值的格式沒驗證；以「加入搜尋資料夾…」當後備。Workspace 自己設定的 build 位置（`WorkspaceSettings.xcsettings`）不讀。
- **舊裝置（40 字元 UDID）跟描述檔比對**：只驗證了目前接著的 USB 手機格式一致。
- **devicectl `hardware.deviceType` 的 iPad 值**：本機清單看到 `iPad` 字樣（模擬器與一支不在線的實機），但沒有接著的 iPad 實機做安裝驗證。
- **macOS 通知在這個非沙盒、硬化執行環境的 app 中的行為**：沒試過。
- **覆蓋安裝會保留 app 資料**：一般 iOS 行為，本專案沒實測。
- 工時是估計，不是量測。
