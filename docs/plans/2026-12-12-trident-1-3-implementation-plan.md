# T46：Trident（原 AppDeployX）1.3 實作計畫

- 撰寫：Builder｜日期：2026-12-12（Asia/Taipei）｜狀態：**owner 已核准（2026-12-12）**，§7 的答覆見下方「Owner 的答覆」。本機 commit 可以做；push、PR、repo 改名、Pages、發佈、裝置操作仍要每次先問 owner。
- 這次做了什麼：只讀。讀了 `origin/main`（406f22e，= 1.2.0 + 一個文件 commit）與 `origin/feature/sparkle-homebrew`（PR #3，head 5bc770d）的原始碼；讀了方向 A 定稿規格（T43-e／T43-g）、Nova 的 T43-b、T43-f、C2 icon 交接文件、我的 T45-c 改名研究；查了 Apple、Sparkle、GitHub 的一手資料。沒有建置、沒有跑測試、沒有碰裝置。
- 標記：**[已驗證]** 讀過一手文件或原始碼；**[推論]** 依原始碼推論、沒實際跑；**[未驗證]** 沒找到一手資料，實作時要先確認。
- 名稱寫法：本文用「Trident」指新名稱，「1.2.0」指目前已發佈的 AppDeployX 1.2.0。

---

## Owner 的答覆（2026-12-12，已核准，優先於本文其他地方）

- **核准**：開始實作 1.3。
- **Q1 App 檔名**：`Trident.app`（1.3 之後不能再改）。
- **Q2 原始碼改名**：專案、target、scheme、資料夾**全部**改成 Trident。
- **Q3 repo 改名與 Pages**：在發佈前做（這樣才能用真正的網址測 Sparkle 更新），但 repo 改名和開 Pages **各自單獨問 owner**，實作的人不自己做。
- **Q4 移除後再加回的 App**：拿「目前最高號＋1」。**不重用號碼，同一個 App 也不行**。要有一個測試，在重用號碼時會失敗。（這也蓋過規格 §3.2「新 App 拿最小的空號」的寫法。）
- **Q5 Debug build 的 bundle id**：用 `.debug` 後綴（`io.github.g761007.trident-ios.debug`）；owner 之後可能還會反對。
- 分支：`feature/v1.3-trident` 從 PR #3 的 head 5bc770d 開。第一個 commit 是這份計畫、規格與 mockup（`docs/design/1.3/`）。

## 0. 結論先講

1. **範圍**：1.3 = 方向 A 的 1.3 切片（「不會裝錯、看得到結果」）＋ C2 icon（`AppIcon.icon`）＋ 改名 Trident（含 bundle id 與一次性設定匯入）＋ Sparkle 與 Homebrew cask（PR #3，跟著改名）。
2. **分支**：在 **PR #3 的 head（5bc770d）之上**開 `feature/v1.3-trident`，做成「疊在 PR #3 上的 PR」（base = `feature/sparkle-homebrew`）。發佈日先合併 PR #3，再把 1.3 PR 的 base 改成 `main` 後合併。理由見 §3。全部在 Orca 新開的工作區（worktree）裡做，不碰 owner 的工作目錄。
3. **改名放在最前面**：分支上的第 2–4 個 commit 就改 bundle id。這樣開發期間的 Debug build 從第一天就用新的 defaults domain，不會再像 1.2 那樣和 owner 正在用的 App 共用設定。
4. **估計**：重新設計 7.5 天（Muse 估 6–8 天，落在範圍內）＋改名、icon、Sparkle 收尾 2 天＋測試與發佈 1.5 天＋緩衝 1 天 ≈ **12 個工作天**。細項見 §6。
5. **最大風險**：資料模型移轉（兩個「最近」清單改成以 App 分組、配 ⌘ 號碼）；1.3 發佈後 bundle id、Team ID、`SUFeedURL`、`.app` 檔名永久凍結，第一次 Sparkle 更新沒辦法事後補救；Icon Composer 是 GUI 工具。
6. **要 owner 決定的 5 題**在 §7；答覆見上方「Owner 的答覆」。

---

## 1. 一手資料查證

### 1.1 SwiftUI（macOS 26，專案 `MACOSX_DEPLOYMENT_TARGET = 26.0`）

來源都是 Apple Developer Documentation，下表的版本是文件上標的最低 macOS 版本。**[已驗證]**

| 規格要用的做法 | API | macOS 最低 | 連結 | 備註 |
|---|---|---|---|---|
| 兩欄（側欄＋詳細區） | `NavigationSplitView` | 13.0 | https://developer.apple.com/documentation/swiftui/navigationsplitview | 1.2.0 已在用 |
| 側欄寬 180–260，預設 196 | `navigationSplitViewColumnWidth(min:ideal:max:)` | 13.0 | https://developer.apple.com/documentation/swiftui/view/navigationsplitviewcolumnwidth(min:ideal:max:) | |
| ⌃⌘S 收起側欄 | `SidebarCommands` | 11.0 | https://developer.apple.com/documentation/swiftui/sidebarcommands | 「Toggle Sidebar」的快捷鍵是 ⌃⌘S：**[未驗證]**，文件只寫「manipulating window sidebars」，實作時在選單裡看 |
| 固定在底部的目標列 | `safeAreaInset(edge:alignment:spacing:content:)` | 12.0 | https://developer.apple.com/documentation/swiftui/view/safeareainset(edge:alignment:spacing:content:) | 或用 VStack 末端；目標列放在 Log 分隔區**外面**（規格難點 3） |
| Log 抽屜（可拖高度） | `VSplitView` | 10.15 | https://developer.apple.com/documentation/swiftui/vsplitview | 只包「手機表＋Log」，目標列不在 split 裡 |
| 目標列背景 | `glassEffect(_:in:)` | 26.0 | https://developer.apple.com/documentation/swiftui/view/glasseffect(_:in:) | 不行時退回 `.regularMaterial` |
| 第 1 行依寬度切換寫法 | `ViewThatFits` | 13.0 | https://developer.apple.com/documentation/swiftui/viewthatfits | |
| 選單與 ⌘1–9 | `CommandMenu`、`CommandGroup`、`keyboardShortcut(_:modifiers:)` | 11.0 | https://developer.apple.com/documentation/swiftui/commandmenu 、https://developer.apple.com/documentation/swiftui/commandgroup 、https://developer.apple.com/documentation/swiftui/view/keyboardshortcut(_:modifiers:) | 空號要「保持可按、按了 beep」：停用的選單項目不會觸發 action，所以空號項目不能 `.disabled`（規格難點 4） |
| 選單讀狀態 | `FocusedValue` | 11.0 | https://developer.apple.com/documentation/swiftui/focusedvalue | 單一視窗 App，**我會直接在 `commands` 裡用 App 的 `@StateObject`**，不用 FocusedValue；比較簡單 |
| 預檢 popover | `popover(isPresented:attachmentAnchor:arrowEdge:content:)` | 10.15 | https://developer.apple.com/documentation/swiftui/view/popover(ispresented:attachmentanchor:arrowedge:content:) | |
| 側欄點手機＝在表上捲到那一列 | `ScrollViewReader` | 11.0 | https://developer.apple.com/documentation/swiftui/scrollviewreader | |
| ⌘K 焦點移到側欄 | `focused(_:)` | 12.0 | https://developer.apple.com/documentation/swiftui/view/focused(_:) | `List` 的 type-to-select 在 macOS 26 是否仍有：**[未驗證]**，做不到就用 `onKeyPress`（macOS 14，https://developer.apple.com/documentation/swiftui/view/onkeypress(_:action:)）自己接 |
| 手機表 | `Table` 或 `List` | 12.0 | https://developer.apple.com/documentation/swiftui/table | 選 `List`＋自訂列：兩行狀態和單列按鈕比較好做（規格難點 2） |
| 視窗大小 | `defaultSize(width:height:)`、`windowResizability(_:)` | 13.0 | https://developer.apple.com/documentation/swiftui/scene/defaultsize(width:height:) 、https://developer.apple.com/documentation/swiftui/scene/windowresizability(_:) | |
| VoiceOver 公告 | `AccessibilityNotification.Announcement` | 14.0 | https://developer.apple.com/documentation/accessibility/accessibilitynotification/announcement | |
| 單列動作 | `accessibilityAction(named:_:)` | 13.0 | https://developer.apple.com/documentation/swiftui/view/accessibilityaction(named:_:) | |
| 空號提示音 | `NSSound.beep()` | 10.9 | https://developer.apple.com/documentation/appkit/nssound/beep() | |

本機工具鏈：Xcode 27.2、macOS 27.0（`xcodebuild -version`、`sw_vers`）。部署目標仍是 26.0，**macOS 26 上的實際外觀要另外找一台 26 的機器看，否則只能在 27 上驗收**（風險 R6）。

### 1.2 Icon Composer（`.icon`）

來源：Apple〈Creating your app icon using Icon Composer〉https://developer.apple.com/documentation/xcode/creating-your-app-icon-using-icon-composer **[已驗證]**

- Icon Composer 從 Xcode 的 Open Developer Tool 打開；圖層用 SVG 或 PNG 匯入；1024×1024；**不要匯出畫布遮罩**，系統會自己套。
- 加進專案：把 `.icon` 檔拖進 Project navigator，然後在 target 的 General › App Icons 確認名稱和 `.icon` 檔名（不含副檔名）一致。原文：「The latest version of Xcode uses the Icon Composer file instead of an existing AppIcon asset catalog in your project.」
- 部署到舊版系統時，Xcode 在建置時自動產生舊式圖示。我們的部署目標是 26，不需要。
- 對我們的影響：
  - 專案的 `AppDeployX/` 是 synchronized group，把 `AppIcon.icon` 放進去就會被加進 target。**[推論]**
  - target 設定 `ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon` 已經是對的。**[推論]**：文件寫的是 General 分頁的 App Icon 欄位，我推論它就是這個 build setting。
  - 舊的 `Assets.xcassets/AppIcon.appiconset` 要刪掉，避免兩個 `AppIcon` 撞名。
- `.icon` 的檔案格式沒有公開規格，所以**一定要用 Icon Composer（GUI）組**，不要手寫。誰來操作見 §5 R-ICON 與風險 R5。
- 交接文件提醒：build 節點的孔要改成真的鏤空（SVG 裡是用底色畫的），否則 Dark、Tinted、Clear 下會露出錯色。

### 1.3 Bundle id `io.github.g761007.trident-ios`

- Apple〈CFBundleIdentifier〉：只能用英數字、`-`、`.`；**不分大小寫**；通常用反向網域。https://developer.apple.com/documentation/bundleresources/information-property-list/cfbundleidentifier **[已驗證]**
- 所以 `io.github.g761007.trident-ios` 合法。**建議全小寫，照這個字串原樣用**；測試 target 用 `io.github.g761007.trident-ios.tests`。
- `io.github.<帳號>` 對應 owner 自己的 `g761007.github.io`，符合「用自己擁有的網域」的慣例。
- 匯入舊設定：`UserDefaults(suiteName: "com.tw.AppDeployX")`。Apple 文件寫明 macOS 上可以指定別的 App 的 bundle id 來讀它的設定，兩邊都不在 sandbox 才行；我們沒有 sandbox。https://developer.apple.com/documentation/foundation/userdefaults/init(suitename:) **[已驗證]**

### 1.4 Sparkle

- 最新版仍是 **2.10.1**（GitHub releases API，2026-10-25 發佈），PR #3 已鎖定 `exactVersion 2.10.1`。**[已驗證]**
- 批次進行中不要立刻重新啟動（規格 §7 的【假設】）：Sparkle 2.10.1 的 `SPUUpdaterDelegate.h` 有 `updater:shouldPostponeRelaunchForUpdate:untilInvokingBlock:`（第 356 行）與 `updater:willInstallUpdateOnQuit:immediateInstallationBlock:`（第 440 行）。`SPUStandardUpdaterController` 可以用 `initWithStartingUpdater:updaterDelegate:userDriverDelegate:` 帶 delegate。https://github.com/sparkle-project/Sparkle/blob/2.10.1/Sparkle/SPUUpdaterDelegate.h **[已驗證：標頭]**
  - 做法：批次進行中時延後 relaunch，批次結束後再呼叫 installHandler。實際在 2.10.1 上的行為：**[未驗證]**，§4.4 有測試 T7。
- 改名相關的限制（T45-c 的結論，讀原始碼得到）：更新時 bundle id 和 Team ID 必須相同；安裝後沿用舊的 `.app` 路徑和檔名。**[已驗證：原始碼]**。1.3 是第一個有 Sparkle 的版本，所以這些限制只約束 1.3 之後。

### 1.5 GitHub 與 Homebrew 現況（2026-12-12 查，唯讀）

- `g761007/AppDeployX`：`has_pages: false`，Pages API 回 404；沒有 `gh-pages` 分支。`g761007/trident-ios` 不存在（404）。**[已驗證：GitHub API]**
- PR #3：OPEN、MERGEABLE，head 5bc770d，base `main`，它的 merge-base 就是 `origin/main` 的 406f22e，也就是 main 在它之後沒有新 commit。**[已驗證]**
- `g761007/homebrew-tap`：只有 `.github`、`Formula`、`README.md`，沒有 `Casks/`。**[已驗證]**
- `trident-ios` 的 cask 和 formula 在 Homebrew 官方都不存在（Scout T45-d 查 formulae.brew.sh API）。
- GitHub repo 改名：網頁和 git 都會轉址，**project site（Pages）URL 不會轉址**；不要再建同名舊 repo。https://docs.github.com/en/repositories/creating-and-managing-repositories/renaming-a-repository **[已驗證，T45-c]**。Release 下載網址會不會轉址：**[未驗證]**，發佈後要測（§4.6）。
- 新的 `SUFeedURL`：`https://g761007.github.io/trident-ios/appcast.xml`。

---

## 2. 架構與資料模型

### 2.1 原則

- **純邏輯放 `nonisolated` 的值型別**，和 1.2.0 的 `BatchPlanner`、`GroupRules`、`InstallPhase` 一樣，全部可以單元測試，不碰 UI、不碰裝置。
- **`AppState` 仍是唯一的 `ObservableObject`**，負責接線和持久化；不在 1.3 換成 `@Observable`。理由：換觀察機制會牽動每個 view，和這次的目標無關。
- **持久化經過一個可注入的 `SettingsStore`**（包住 `UserDefaults`）。測試時注入測試專用 suite，不碰 owner 的真實設定。1.2.0 是直接呼叫 `UserDefaults.standard`，測不到移轉。

### 2.2 新的純型別（`Sources/Model/`）

```swift
/// 一個 build 的身分：路徑＋建置時間＋CFBundleVersion，任一改變就是新 build（規格 §3.4）
nonisolated struct BuildIdentity: Codable, Hashable, Sendable {
    var path: String            // .app 的標準化路徑
    var buildDate: Date?        // _CodeSignature/CodeResources 的 mtime（1.2.0 已在用）
    var buildNumber: String?    // CFBundleVersion
}

/// 側欄的一個 App（以 bundle id 為鍵）
nonisolated struct AppEntry: Codable, Identifiable, Sendable {
    var id: String              // bundle id
    var displayName: String
    var slot: Int?              // 1...9；nil = 沒有號碼
    var preferredPath: String?  // 使用者上次選的 .app（Debug／Release 可能不同）
    var addedAt: Date
}

/// 側欄順序與 ⌘ 號碼（規格 §3.2，S8）
nonisolated struct AppRoster: Codable, Sendable {
    var entries: [AppEntry]            // 陣列順序 = 加入順序 = 側欄順序
    var highestSlotEverUsed: Int       // high-water mark，只增不減（1.5 的「整理順序」才會重設）
    var retiredSlots: [Int: String]    // 空號 → 原本的 App 名稱，用於「⌘3 沒有對應的 App（Orbit Notes 已移除）」
    mutating func add(_ entry: AppEntry)          // slot = highest+1，超過 9 則 nil；不找最小空號
    mutating func remove(bundleID: String)        // slot 變空號，記進 retiredSlots，不往前補
    func resolve(slot: Int) -> SlotResolution     // .app(bundleID) / .empty(removedName) / .neverUsed
}

/// 每個 App 的「上一批」（規格 §3.1）：實際嘗試安裝的手機，略過的不算
nonisolated struct AppBatchRecord: Codable, Sendable {
    var bundleID: String
    var startedAt: Date
    var results: [DeviceResult]        // 每支：deviceID、上次看到的名稱、outcome、裝的 build 號、時間
    var deviceIDs: [String] { results.map(\.deviceID) }
    var mixedBuilds: [String: Int]     // 「混合 build：318 ×1 · 319 ×1」（S5，AF07）
}

/// 「仍要安裝」：這支手機 × 這個 App × 這個 build（規格 §3.4，S6）
nonisolated struct InstallOverride: Hashable, Sendable {
    var deviceID: String
    var bundleID: String
    var build: BuildIdentity
}
nonisolated enum OverrideRules {
    /// 目前 build 和覆寫時的 build 不同 → 這支手機「已恢復檢查」
    static func status(for deviceID: String, app: String, current: BuildIdentity,
                       overrides: Set<InstallOverride>) -> OverrideStatus   // .none / .active / .resumed(oldBuild)
}

/// 勾選與依據（規格 §3.1、表頭文字）
nonisolated struct TargetSelection: Equatable, Sendable {
    var checked: Set<String>
    var basis: Basis   // .lastBatch(matchingGroup: UUID?) / .group(UUID) / .manual(from: Basis) / .none
}
nonisolated enum TargetRules {
    /// 換 App：勾選整個換成該 App 的上一批（含未連線的，顯示「未連線 · 將略過」），沒有上一批就清空
    static func onSwitch(to bundleID: String, records: [String: AppBatchRecord], groups: [DeviceGroup]) -> TargetSelection
    static func revert(_ s: TargetSelection, records: …) -> TargetSelection   // 「還原」只撤銷手動修改
}

/// 計數（規格 §3.8）與第 2 行（§3.12）
nonisolated enum TargetCounts { … }       // 「3 台連線 · 2 勾選：2 會安裝 · 1 略過」，各項加總 = 共 N 台
nonisolated enum StatusLine {             // 4 級排序、合併、⚠、「＋N 項」
    static func compose(_ items: [StatusItem], fitting width: …) -> (visible: [StatusItem], overflow: [StatusItem])
}

/// 重試前比對 build（規格 §3.5，S5）
nonisolated enum RetryRules {
    static func plan(lastBatchBuild: String, onDisk: BuildReadResult) -> RetryPlan
    // .sameBuild / .newBuild(319) / .unreadable（正在寫入 → 停用，寫「稍候」；不當成新 build）
}
```

`StatusLine.compose` 的寬度判斷放在 view（`ViewThatFits`）；純函式只負責排序、合併、決定顏色和 ⚠，這部分可以測。

### 2.3 規則和 1.2.0 不同的地方（要特別小心）

| 規則 | 1.2.0 | 1.3 |
|---|---|---|
| 選 App 時勾哪些手機 | 先群組，再 `LastTargetsByBundleID`；只勾**已連線**的 | **先上一批，再群組**；上一批的手機全部勾回，**未連線的也保留**並寫「未連線 · 將略過」 |
| 都沒有紀錄時 | `InstallGate.nextChecked` 會自動勾第一台 | **不自動勾**（AF09，S7）。這條要拿掉 |
| 「仍要安裝」 | `preflightOverrides: Set<deviceID>`，換 App 就清空 | 鍵是 裝置 × App × build；換 App 不清空，回來照樣在；build 變了自動恢復檢查 |
| 上一批 | 全域一筆 `LastBatch`（appPath＋裝置） | 每個 App 一筆 `AppBatchRecord`，含每支的結果與 build 號 |
| 再裝一次 | ⌘R 是「Install Again」 | ⌘R ＝ 目標列主要按鈕，按下時重讀磁碟上的 build |
| 新 build | 橫幅（banner），可忽略 | 標題列與目標列原地更新、「剛建置」標記；拿掉橫幅 |
| Log 快捷鍵 | ⇧⌘L | ⌥⌘L（規格 §4） |
| build 清單 | 全部 App 合計前 10 個 | 改成**每個 bundle id 各留最新幾個**，否則常 build 的 App 會把其他 App 擠出 build 選單 |

### 2.4 保留、修改、替換

| 檔案（1.2.0／PR #3） | 處理 |
|---|---|
| `Backend/*`、`BatchEngine`、`ProcessRunner`、`AsyncLimiter`、`ErrorTranslator`、`DeployError`、`InstallPhase`、`Device`、`ProvisioningProfile`、`Preflight`、`BuildWatcher` | **保留不動**。安裝流程本身沒有要改 |
| `BatchEngine` | 小改：「重試 → 新 build」需要用新的 `.app` 路徑對部分裝置開新的一批，結果併回同一個 `AppBatchRecord`。用現有的 `start(appURL:…)`，不改 `rerun` |
| `BatchPlanner`、`InstallGate.deviceBlockReason` | 保留；`BatchPlanner.plan` 的 `overrides` 參數改成由 `OverrideRules` 算出的 deviceID 集合 |
| `InstallGate.nextChecked` | **刪除**（見 §2.3） |
| `GroupRules`、`DeviceGroup` | 保留資料格式（移轉不必改）；`autoCheck` 改成「上一批優先」並移到 `TargetRules` |
| `BuildScanner` | 改上限規則（每個 bundle id 各留 N 個）；判斷「仍在寫入」的 3 秒規則沿用給 `RetryRules` |
| `NewBuildRule`、`Views/NewBuildBanner` | 替換：改成標題列「剛建置」標記與第 2 行訊息 |
| `LastBatch` | 替換成 `AppBatchRecord`；舊型別只留在移轉程式裡解碼 |
| `BatchSummary+Text` | 保留，改計數字串成規格 §3.8 的公式；通知也用同一個公式 |
| `AppState`、`AppState+Batch`、`+Groups`、`+Builds` | 大改：接上新的純型別、`SettingsStore`、per-app 狀態；拿掉 `installAgain`、橫幅、`recentAppURLs` |
| `ContentView`、`Views/*`（Sidebar、AppCard、BatchResult、RecentBuilds、LogDrawer） | **替換**成方向 A 的版面：`SidebarView`（App 區＋手機區）、`AppHeaderView`（含 build 選單）、`DeviceTableView`、`LogDrawer`（底部，沿用現有的 log 緩衝）、`TargetBarView`、`EmptyStates` |
| `AppDeployX.swift` | 加 `CommandMenu("部署")`、`SidebarCommands`、⌘1–9；保留 PR #3 的 `CommandGroup(after: .appInfo)` |
| `Updates/Updater.swift` | 加 delegate：批次進行中延後 relaunch |

### 2.5 設定移轉（1.2.0 → 1.3）

啟動時依序跑兩步，都是冪等，可以重跑：

**第 1 步：從舊 domain 匯入**（只在新 domain 沒有 `LegacyImportDone` 時）

- 來源 `UserDefaults(suiteName: "com.tw.AppDeployX")`，**只讀，不刪不改**，使用者隨時可以回去用 1.2.0。
- 白名單：`DeviceGroups`（先用 `GroupRules.decode` 驗證）、`LastTargetsByBundleID`、`CheckedDeviceIDs`、`BuildSearchFolders`、`LaunchAfterInstall`、`MaxConcurrentInstalls`、`LastAppBundlePath`、`RecentAppBundlePaths`、`LastBatch`（給第 2 步換算用）。
- 每個 key 只在新 domain 還沒有值時才寫。
- 不搬：`ForceBackend`、`LogDrawerExpanded`、`NSWindow Frame …`、`SU*`。
- 寫一行 Log，並在第 2 行顯示一次「已從 AppDeployX 匯入 N 個群組、M 個 App」（第 4 級，灰色）。

**第 2 步：結構移轉 v1 → v2**（只在 `SettingsSchemaVersion < 2` 時）

1. **建立側欄 App 清單，依最近使用排 ⌘ 號碼**（owner 決定）：
   1. `LastAppBundlePath`（最後開的那個）；
   2. `RecentAppBundlePaths` 的順序（最新在前）；
   3. `LastTargetsByBundleID` 和群組 `bundleIDs` 裡出現、而且掃描時找得到 build 的其他 bundle id，依最新 build 時間排序；
   4. 讀每個路徑的 `Info.plist` 取得 bundle id，**以 bundle id 去重**（同一個 App 的 Debug／Release 只算一個，`preferredPath` 取較新的那次使用）。
   - 依上面順序配 slot 1..n（最多 9），`highestSlotEverUsed = min(n, 9)`，之後固定。
   - 路徑已不存在、也找不到任何 build 的 bundle id：**不加進清單**，避免一開始就有一堆「找不到 build」的列。【假設，§7 不另外問】
2. **每個 App 的上一批**：`LastTargetsByBundleID[bid]` → `AppBatchRecord`（結果標成「來自 1.2，沒有結果」）。舊的全域 `LastBatch` 只在它的 App 沒有 `LastTargetsByBundleID` 時才用（規格 §3.1 的【假設】）。
3. **目前的 App** = `LastAppBundlePath` 的 App。它有上一批就勾上一批，沒有才用匯入的 `CheckedDeviceIDs`（依據寫「已手動修改」）。
4. 群組原樣保留（格式沒變）。
5. 寫 `SettingsSchemaVersion = 2`。

**新增的 key**（之後的匯入不用再管）：`AppRoster`、`AppBatchRecords`、`SettingsSchemaVersion`、`LegacyImportDone`、`LogDrawerHeight`。「仍要安裝」只放在記憶體，App 重開就沒有（往安全的方向失效）。

---

## 3. 分支與 PR 策略

### 3.1 選擇：疊在 PR #3 上

- 從 `origin/feature/sparkle-homebrew`（5bc770d）開 `feature/v1.3-trident`。
- PR 的 base 設成 `feature/sparkle-homebrew`，這樣 diff 只顯示 1.3 的工作，和 PR #3 分開審。
- 改名需要改到的 PR #3 內容（`SUFeedURL`、cask token、`prepare-update.sh`、`release.sh`）**在 1.3 分支上改**，不回頭改 PR #3。PR #3 保持 5bc770d 不動，已經驗證過的 T2／T3／T6 結果仍然對應那個 commit。
- 發佈日：先合併 PR #3 到 main（merge commit），再把 1.3 PR 的 base 改成 `main`（`gh pr edit --base main`），diff 會自動縮成只剩 1.3 的部分，再合併。

**為什麼不選其他做法：**

| 做法 | 為什麼不選 |
|---|---|
| 先把 PR #3 合併到 main | owner 已決定 Sparkle 跟重新設計一起出。main 上會有指向舊 repo 名稱的 `SUFeedURL`，之後還要再改一次 |
| 另開 integration 分支，把 PR #3 merge 進去 | 多一個 merge commit，PR #3 的 commit 會在兩條路徑出現，審查比較亂 |
| 重新 rebase PR #3 的 commit | 會改掉 5bc770d，之前的 Sparkle 驗證就對不上 commit |

- main 從 406f22e 之後沒有新 commit，所以疊上去不會有衝突。如果之後 main 有新的文件 commit，在 1.3 分支 merge main 一次即可，不 rebase 已推送的分支。

### 3.2 工作區

- 用 Orca worker 在**新的工作區**（`--worktree new-child`）裡做。owner 的工作目錄、目前所在分支、未提交的東西都不碰。
- 開發期 Debug build 的 bundle id 已經是新的（見 commit 3），所以和 owner 正在用的 AppDeployX 1.2.0 的設定完全分開。若 §7 Q5 選 `.debug` 後綴，連 owner 之後安裝的正式 Trident 也分開。
- 本地 commit；**push 分支、開 PR 都要 owner 先核准**。

### 3.3 預計的 commit（依序）

每個 commit 都要能建置、全部測試通過才提交。

| # | Commit | 內容 |
|---|---|---|
| 1 | `docs: add the 1.3 plan and the direction A spec` | 計畫複製到 `docs/plans/2026-12-12-trident-1-3-implementation-plan.md`（owner 規定）；規格（`direction-a-spec.md`）和 15 張 mockup 複製到 `docs/design/1.3/` |
| 2 | `refactor: rename the project, target, scheme and folders to Trident` | 純機械式改名：`git mv`、pbxproj、scheme、`@testable import Trident`。只在 §7 Q2 選「全改」時做 |
| 3 | `feat: change the product name to Trident and the bundle id to io.github.g761007.trident-ios` | `PRODUCT_NAME`、兩個 bundle id、`TEST_HOST`、視窗標題、`BatchSummary+Text` 字串、暫存檔名與 queue 標籤 |
| 4 | `build: move the feed URL, release scripts and cask to the new name` | `SUFeedURL` → `…/trident-ios/appcast.xml`；`Config/Trident-Info.plist`；`release.sh`、`prepare-update.sh`（`GITHUB_REPO`、zip 名稱、`Trident.app`、appcast title、tap 路徑）；cask 改成 `packaging/homebrew/Casks/trident-ios.rb`（`zap` 同時列新舊兩個 domain） |
| 5 | `feat: add SettingsStore and the one-time import from AppDeployX 1.2` | §2.5 第 1 步＋測試 |
| 6 | `feat: add BuildIdentity, AppRoster and fixed ⌘ slots` | ＋測試（S8） |
| 7 | `feat: keep the last batch per app and reset checks on app switch` | `AppBatchRecord`、`TargetRules`；拿掉 `nextChecked`＋測試（S2、S3、S4、S7） |
| 8 | `feat: scope Install Anyway to device, app and build` | `OverrideRules`＋測試（S6） |
| 9 | `feat: compare the build before retry and count mixed builds` | `RetryRules`、`TargetCounts`＋測試（S1、S5） |
| 10 | `feat: order and merge the target bar status line` | `StatusLine`＋測試 |
| 11 | `feat: migrate 1.2 settings to the per-app model` | §2.5 第 2 步＋測試 |
| 12 | `refactor: wire AppState to the per-app model` | 拿掉全域 `LastBatch`、`installAgain`、橫幅、`recentAppURLs`；BuildScanner 每個 bundle id 各留 N 個 |
| 13 | `feat: add the split view, app sidebar and app header` | AF01、AF15 |
| 14 | `feat: add the device table, preflight popover and Install Anyway` | AF05、AF08、AF09 |
| 15 | `feat: add the bottom log drawer and the fixed target bar` | AF02、AF03、AF13（手機選單、群組、存成群組、編輯群組 ›） |
| 16 | `feat: add empty and error states` | AF10、AF11、AF14 |
| 17 | `feat: add the Deploy menu, ⌘1–9 and keyboard shortcuts` | ⌘R、⌥⌘R、⌘.、⌘K、⌘1–9、⇧⌘R、⌥⌘L、`SidebarCommands` |
| 18 | `feat: postpone Sparkle relaunch while a batch runs` | `SPUUpdaterDelegate` |
| 19 | `feat: add accessibility labels and announcements` | 規格 §6 |
| 20 | `test: add a Debug-only fixture mode for UI checks` | 只在 Debug 編譯的啟動參數，注入假的手機與批次狀態，用來截 900×600 的圖；Release 不含 |
| 21 | `feat: replace the app icon with AppIcon.icon` | C2；刪掉 `AppIcon.appiconset` |
| 22 | `docs: update README, CLAUDE.md, releasing.md and add 1.3.0 notes` | 「Trident for iOS」、「formerly AppDeployX」、「Upgrading from AppDeployX 1.2」小節、新的 `defaults` 指令、Homebrew 指令 `brew install --cask g761007/tap/trident-ios` |
| 23 | `chore: bump the version to 1.3.0 (4)` | `MARKETING_VERSION = 1.3.0`、`CURRENT_PROJECT_VERSION = 4`（Sparkle 比的是這個，要比 1.2.0 的 3 大） |

歷史文件（`docs/release-notes/1.1.0.md`、`1.2.0.md`、`docs/plans/*`）不改名。

---

## 4. 測試計畫

指令沿用 CLAUDE.md：`xcodebuild test -project <project> -scheme <scheme> -destination 'platform=macOS'`。1.2.0 有 118 個測試，全部要繼續通過。每個 commit 前都跑。

### 4.1 行為規則單元測試（S1–S8 與 §3 規則）

| 情境 | 測試會檢查什麼（會在邏輯錯時失敗） |
|---|---|
| S1 同一路徑剛 build 完 | `BuildIdentity` 的 mtime 或 build 號變了 → 判為新 build；勾選仍是這個 App 的上一批；第 2 行出現「剛建置 (319)」（灰） |
| S2 換 App | A 手動勾了 X，換到 B → 勾選 = B 的上一批，X 不帶過去；B 沒有上一批 → 清空；依據文字 = 「依 B 上一批」；上一批剛好等於某群組 → 「（＝群組 …）」；上一批優先於群組 |
| S3 有一支沒接 | 勾選裡的離線手機：不算進「會安裝」、不從上一批刪除、第 2 行第 2 級寫出名稱；全部離線 → 停用原因第 3 種 |
| S4 結果屬於別的 App | 批次跑 A 時切到 B：B 的頁面沒有 A 的結果；B 的安裝停用、第 2 行第 1 級寫原因；A 的紀錄完成後只寫進 A |
| S5 重試前 build 變了 | `RetryRules`：同 build → `.sameBuild`；build 號不同 → `.newBuild(319)`；`CodeResources` 在 3 秒內剛改或讀不到 Info.plist → `.unreadable`（不當成新 build）；重試後混合 build 計數 = 318 ×1、319 ×1 |
| S6 仍要安裝後出新 build | 覆寫 (D, Lumen, 318) → 318 時有效；換成 319 → `.resumed(318)`；第 2 行第 3 級；換 App 再回來覆寫仍在；只對那一支 × 那個 App |
| S7 從沒裝過就按 ⌘R | 沒有上一批 → 勾選空、主要按鈕停用、原因是第 3 種；**不會自動勾第一台**（1.2.0 會，這是回歸測試） |
| S8 號碼固定 | ⌘1–4 用過後移除 ⌘3、加新 App → 新的是 5，3 保持空號；移除最大號 4 再加 → 仍是 5；用到 9 之後新 App 沒有號碼；`resolve(3)` 回傳 `.empty("Orbit Notes")`；不會因移除而改動其他 App 的號碼 |
| 計數 | 各種組合下「已安裝＋失敗＋略過＋安裝中＋等待＝共 N 台」；按鈕 N =「會安裝」；通知字串同公式 |
| 第 2 行 | 4 級排序；同級依表上順序；任一項橘 → 整行橘、⚠ 只一個；第 1 級出現時其他級收進「＋N 項」；空號提示獨佔 4 秒 |
| 群組 | 選群組只改目前 App 的勾選、不換 App；群組上次用於別的 App → 第 4 級「這組上次裝的是 X」；存成群組／更新／改名／刪除沿用 1.2.0 測試 |

### 4.2 移轉與匯入測試

全部用注入的測試 suite（兩個：假裝的舊 domain、新 domain），測完刪掉，不碰任何真實 domain。

- 沒有舊資料 → 什麼都不寫、旗標設好、沒有提示。
- 有舊資料 → 白名單 key 都搬過來；`ForceBackend` 等不搬。
- 新 domain 已經有值 → 不覆蓋。
- 重跑 → 不重複匯入、不重排號碼。
- 舊 domain 在匯入前後的內容逐 key 相同（確認沒被改）。
- 損壞的 `DeviceGroups` → 不寫入、記一行 Log、其他 key 照搬。
- ⌘ 號碼：`LastAppBundlePath` 是 1、`RecentAppBundlePaths` 依序、同 bundle id 的 Debug／Release 只算一個、超過 9 個沒有號碼、`highestSlotEverUsed` = min(n, 9)。
- 上一批：`LastTargetsByBundleID` → 每個 App 一筆；全域 `LastBatch` 只補缺的那個 App。
- 目前 App 的勾選：有上一批用上一批；沒有才用舊的 `CheckedDeviceIDs`。
- 在建好的測試 App 上做一次端到端檢查：先用 `defaults` 在**測試用的舊 domain 名稱**寫入一份假的 1.2.0 設定，啟動測試 build，看側欄和號碼。不碰 owner 的 `com.tw.AppDeployX`。

### 4.3 UI 檢查（不接裝置）

- 用 commit 20 的 Debug fixture 模式，在 900×600、淺色和深色各截一次，對照 AF01–AF11、AF13–AF15 的 1.3 部分。AF12 不做（1.4 以後）。
- 每張檢查：目標列和按鈕不捲動、Log 展開時 5 支以內不捲動、第 2 行優先順序、計數一致、按鈕停用與原因。
- Accessibility Inspector：橘色小字在淺色背景的對比 ≥ 4.5:1（規格【假設】）、VoiceOver 標籤、減少動態效果時沒有閃爍。
- 鍵盤：⌘1–9（含空號 beep）、⌘K（側欄顯示和收起兩種）、⌘R、⌥⌘R、⌘.、⇧⌘R、⌥⌘L、⌃⌘S、Tab 順序。
- 用之前驗證過的安全做法跑測試 App：找視窗用 PID，不用名稱。

### 4.4 Sparkle 更新測試

用測試 bundle id（新 id 加 `.sparkletest` 後綴）與本機 http feed，沿用 PR #3 的做法：

- T2 更新成功、T3 簽章被改 → 拒絕、T6 沒有新版本／不降級：在新名稱、新 id 下重跑。
- **T7（新）**：批次進行中按「Install and Relaunch」→ 延後到批次結束才重新啟動；批次中結束 App → 結束時安裝。
- **T8（新）**：兩個 Developer ID 簽章、公證過的 build，透過 **HTTPS 的 GitHub Pages** 更新。這是 PR #3 還沒測的項目，也是發佈後沒辦法補救的一項。要先改 repo 名稱並開 Pages，見 §7 Q3。
- `release.sh` 全程跑一次真的公證（新 id、新檔名），`spctl` 要看到 Notarized Developer ID。

### 4.5 裝置測試（只用 owner 自己的手機，每次先問 owner）

- 主要 USB（owner 說平常用 USB）：2 支 USB 一批、換 App 再 ⌘R、拔掉一支（S3）、重試前重 build（S5）、仍要安裝後重 build（S6）、取消一支、安裝後啟動、完成通知（新 bundle id 第一次會再問權限）。
- 這次沒做裝置前驗證（owner 決定跳過），所以第一次上手機時把結果寫進 item，失敗就停下來回報。

### 4.6 Homebrew（發佈時，用真的 tap）

- **T4**：`brew install --cask g761007/tap/trident-ios` → 打開 → `brew uninstall --zap` 後檢查新舊兩個 domain 的 Preferences、Caches、HTTPStorages、Saved Application State 都清掉。
- **T5**：Brew 裝的 1.3.0 用 Sparkle 更新到下一版之後，`brew upgrade` 不會去動它（`auto_updates true`），`brew outdated --greedy` 的行為記錄下來。完整的 T5 要等第二個版本，1.3.0 當下只能做到「Sparkle 檢查更新顯示已是最新」。
- `brew style`、`brew audit --strict --online`（tap 裡的實際檔案）。
- 舊 repo 網址的 release 下載連結會不會轉址：用 `curl -I` 測 `AppDeployX-1.2.0.zip` 的舊網址（T45-c 的未驗證項目）。

---

## 5. 發佈順序（每一步都標出要 owner 核准的地方）

| 步驟 | 內容 | owner 核准 |
|---|---|---|
| R0 | 核准這份計畫，回答 §7 | **要** |
| R1 | 開工作區、本地 commit 1–23、跑 §4.1–4.3 | 不需要（本地） |
| R-ICON | 用 Icon Composer 組 `AppIcon.icon`（GUI 操作） | **要**：由我透過畫面操作工具做，或請 owner 花約 15 分鐘照圖層表組；見風險 R5 |
| R-DEV | 裝置測試（§4.5） | **要，每次** |
| R2 | GitHub 把 `g761007/AppDeployX` 改名為 `g761007/trident-ios`。之後絕不再建名為 AppDeployX 的 repo | **要（對外）** |
| R3 | 建 `gh-pages`（只有空的 `appcast.xml`、`.nojekyll`），在 repo 設定從 `gh-pages` 開 Pages。確認 `https://g761007.github.io/trident-ios/appcast.xml` 回 200 | **要（對外）** |
| R4 | （Q3 選早做時）T8：發佈前用一個暫時的測試 feed 檔做 HTTPS 更新測試，測完刪掉 | **要（對外，暫時）** |
| R5 | push `feature/v1.3-trident`、開 PR（base = `feature/sparkle-homebrew`）；必要時請 Critic 審 | **要（對外）** |
| R6 | 合併 PR #3 → main；1.3 PR 改 base 為 main → 合併 | **要（每個 PR）**；我不自行合併 |
| R7 | 在 main 的 merge commit 打 annotated tag `v1.3.0`，只 push tag | **要** |
| R8 | 從 merge commit 的 detached worktree 跑 `release.sh`（簽章、公證、staple），`OUTPUT_DIR` 在 repo 外；`gh release create v1.3.0 --verify-tag --latest Trident-1.3.0.zip Trident-1.3.0.zip.sha256`；下載回來重驗 | **要（對外）** |
| R9 | `prepare-update.sh`：產生 appcast 項目並在本地 commit 到 `gh-pages` 的 checkout；push `gh-pages` | **要（push）** |
| R10 | 把 `Casks/trident-ios.rb` 加進 `g761007/homebrew-tap` 並 push；跑 T4、T5 | **要（push）** |
| R11 | GitHub repo 的 About、Topics、homepage 改成 Trident；在 v1.2.0 的 release 說明加一行「已改名為 Trident for iOS，請到 …下載 1.3」。README 已在 R6 隨 PR 進 main | **要（對外）** |
| R12 | 在專案記憶寫下凍結項目：bundle id、Team ID、`SUFeedURL`、`.app` 檔名 | 不需要 |

順序上的硬限制：**R2（改 repo 名稱）一定在 R3（開 Pages）之前**；R3 一定在 R9（推 appcast）之前；R8 的 zip 一定在 R9、R10 之前存在。owner 本機 checkout 的 remote 舊網址會轉址，要不要 `git remote set-url` 由 owner 自己決定，我不動。

---

## 6. 估計與主要風險

### 6.1 天數（一個 worker，連續工作日）

| 部分 | 天數 |
|---|---|
| 改名（commit 2–4，含 Q2 全改） | 0.75 |
| 設定匯入＋移轉（commit 5、11） | 1.0 |
| 純規則型別與測試（commit 6–10） | 1.5 |
| AppState 接線（commit 12） | 0.75 |
| UI：側欄、標題列、手機表、Log、目標列、空狀態（commit 13–16） | 2.5 |
| 選單與快捷鍵、Sparkle 延後、輔助使用、fixture 模式（commit 17–20） | 1.25 |
| Icon（commit 21，含 Icon Composer） | 0.5 |
| 文件、版本（commit 22–23） | 0.5 |
| UI 檢查、Sparkle 測試（§4.3、§4.4） | 1.0 |
| 發佈（R2–R11，含 owner 等待時間外的實際操作） | 1.0 |
| 裝置測試回饋的修正、緩衝 | 1.0 |
| **合計** | **≈ 11.75（約 12 天）** |

方向 A 的部分（commit 5–20 的重新設計）約 7.5 天，在 Muse 估的 6–8 天內，但已經偏上緣。Nova 提醒要先確認移轉這一項才能相信 6–8 天；我把移轉單獨算了 1 天。

### 6.2 主要風險

| # | 風險 | 影響 | 緩解 |
|---|---|---|---|
| R1 | **第一次 Sparkle 更新出錯沒辦法補救**：1.3 之後 bundle id、Team ID、`SUFeedURL`、`.app` 檔名都凍結；若 feed URL 或簽章有誤，1.3 使用者永遠收不到更新 | 高 | 發佈前做 T8（HTTPS Pages、Developer ID）；`release.sh` 的公鑰檢查；§7 Q1、Q3 |
| R2 | **移轉配錯號碼或漏掉 App** | 中：⌘ 號碼一配就固定，配錯使用者要等 1.5 的「整理順序」 | 移轉是純函式＋大量測試；第一次啟動提示匯入結果；舊 domain 不動，可退回 1.2.0 |
| R3 | **按下前比對 build 的時機**：Xcode 正在寫 build 時讀到一半 | 中：可能誤判成新 build，或裝到不完整的 build | 沿用 1.2.0 的 3 秒穩定規則；`.unreadable` 時停用並寫「稍候」 |
| R4 | **macOS 26 上的 SwiftUI 細節**：type-to-select、`VSplitView` 與目標列、`glassEffect` 外觀、空號選單項目 | 中 | 都有退路（`onKeyPress`、VStack＋自訂分隔、`.regularMaterial`）；本機是 macOS 27，要找 26 驗收（R6） |
| R5 | **Icon Composer 是 GUI**，`.icon` 格式沒有公開規格 | 低到中：卡住 icon 那個 commit | 由 owner 核准我用畫面操作工具做，或 owner 自己組；不手寫 `.icon` |
| R6 | 本機只有 macOS 27，部署目標是 26 | 中：26 上的版面、Liquid Glass 可能不同 | 請 owner 提供一台 26 的環境做最後 UI 檢查，沒有就在報告寫明「只在 27 驗證」 |
| R7 | 換 bundle id 的使用者成本：通知要重新允許、Dock 要重新釘選、舊 App 不會自動移除 | 低 | README「Upgrading from AppDeployX 1.2」小節與 1.3.0 release notes |
| R8 | `Trident.app` 和其他叫 Trident 的 Mac App 撞檔名（例如 Zoho Trident；它的實際檔名**[未驗證]**） | 低到中：Homebrew 遇到同名 `.app` 會拒絕安裝；檔名發佈後就凍結 | §7 Q1 |

---

## 7. 要 owner 決定的問題（5 題，已答覆：Q1 A、Q2 A、Q3 發佈前做但各自先問、Q4 B、Q5 A）

**Q1. App 的檔名（發佈後永久不能改）要用哪一個？**
- A. `Trident.app`（**建議**）：和顯示名稱一致、最短；Finder、Dock、Spotlight 都寫 Trident。
- B. `Trident for iOS.app`：和其他叫 Trident 的 Mac App（例如 Zoho Trident）撞名的機會較小，但檔名有空格、較長。
- 建議 A，前提是先請 Scout 唯讀查一下 Zoho Trident 安裝後的實際檔名；若它也叫 `Trident.app`，改選 B。

**Q2. 原始碼裡的專案、target、scheme、資料夾要不要也改名成 Trident？**
- A. 全改（**建議**）：一個純機械式 commit，放在最前面；之後新寫的檔案都直接在新位置，之後不會一直看到兩個名字。
- B. 只改產品名稱和 bundle id，原始碼結構保留 AppDeployX：diff 較小，但專案裡永遠混著舊名稱。

**Q3. 什麼時候改 repo 名稱並開 Pages？**
- A. 計畫核准後、發佈前就做（**建議**）：才能在發佈前用 HTTPS Pages 和 Developer ID build 測真正的 Sparkle 更新（T8）。測試用的 feed 檔是暫時的，測完刪掉。
- B. 發佈當天才做：對外變動集中在同一天，但第一次 HTTPS 更新要等 1.3.1 才會測到，出錯就無法補救。

**Q4. 從清單移除的 App 又加回來時，要給它什麼號碼？**（規格只寫了「新 App」）
- A. 如果它原本的號碼還是空號，就還給它（**建議**）：⌘3 還是同一個 App，不違反 S8，習慣不會被打斷。
- B. 照新 App 處理，拿「曾用過的最大號＋1」：規則最單純，但誤刪再加回的 App 會換號碼。

**Q5. Debug build 要不要用不同的 bundle id（`io.github.g761007.trident-ios.debug`）？**
- A. 要（**建議**）：開發和測試用的 build 永遠不會改到 owner 平常用的 Trident 設定，也不會和它搶同一個 bundle id。代價是 owner 手動測 Debug build 時，群組等設定要另外建一次（或從 1.2.0 再匯入一次）。
- B. 不要：Debug 和正式版共用設定，比較方便，但測試會改到真實設定（1.2 時就發生過）。

---

## 8. 沒驗證的部分與假設

- 都沒有建置或執行，§1 的 API 只查了文件，實際行為要在實作時確認；標成 **[未驗證]** 的項目：⌃⌘S 的快捷鍵、`List` type-to-select、`.icon` 和 build setting 的對應、Sparkle 延後 relaunch 的實際行為、release 舊網址轉址、Zoho Trident 的檔名。
- 移轉時不加入「找不到 build」的舊 App、「仍要安裝」只存在記憶體，是我的假設，沒列入 §7。
- 天數是估計，沒有實際做過方向 A 的任何一部分；macOS 26 上的實際外觀沒看過。
- PR #3 在 5bc770d 的驗證結果（T2／T3／T6、真金鑰的 `sign_update`、測試公證）沿用之前的紀錄，這次沒有重跑。
