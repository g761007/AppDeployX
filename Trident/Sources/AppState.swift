//
//  AppState.swift
//  Trident
//
//  Created by Daniel Hsieh on 2025/11/19.
//

import SwiftUI
import Combine
import AppKit

class AppState: ObservableObject {
    /// Persistent settings: UserDefaults.standard in the app, a throwaway suite in tests.
    let settings: SettingsStore
    var defaults: UserDefaults { settings.defaults }

    @Published var devices: [Device] = []
    /// Devices to install to. Kept across launches; may include devices that are not connected now.
    @Published var checkedDeviceIDs: Set<String> = [] {
        didSet { defaults.set(Array(checkedDeviceIDs).sorted(), forKey: "CheckedDeviceIDs") }
    }
    @Published var appURL: URL? {
        didSet {
            saveLastAppURL()
            appInfo = appURL.flatMap { try? AppBundleInfo.read(appURL: $0) }
            preflightOverrides = []
            loadProfile()
            applyRememberedDevices()
            if let url = appURL {
                addRecentApp(url)
            }
        }
    }
    /// Info.plist values of the chosen app, or nil when unreadable.
    @Published private(set) var appInfo: AppBundleInfo?
    /// The chosen app's embedded provisioning profile, or nil (no profile, or still loading).
    @Published var appProfile: ProvisioningProfile?
    /// Devices whose preflight problem the user chose to ignore ("Install Anyway"); reset when the app changes.
    @Published var preflightOverrides: Set<String> = []
    @Published var launchAfterInstall: Bool = false {
        didSet { defaults.set(launchAfterInstall, forKey: "LaunchAfterInstall") }
    }
    @Published private(set) var logLines: [LogLine] = []
    /// Show only this device's log lines; nil shows everything.
    @Published var logFilterDeviceID: String?
    var visibleLogText: String { LogLine.render(logLines, deviceID: logFilterDeviceID) }
    @Published var isRefreshing: Bool = false
    /// Named device groups; each remembers the apps it was used for.
    @Published var groups: [DeviceGroup] = [] {
        didSet { defaults.set(try? JSONEncoder().encode(groups), forKey: "DeviceGroups") }
    }
    /// The group whose members are checked now (applied by the user or for the chosen app).
    @Published var activeGroupID: UUID?
    /// Devices each app (bundle id) was last installed to, used when no group is remembered for it.
    var lastTargetsByBundleID: [String: [String]] {
        get { defaults.dictionary(forKey: "LastTargetsByBundleID") as? [String: [String]] ?? [:] }
        set { defaults.set(newValue, forKey: "LastTargetsByBundleID") }
    }
    /// The newest device builds in DerivedData (and added folders), newest first.
    @Published var recentBuilds: [BuildCandidate] = []
    /// Extra folders searched for builds, besides DerivedData.
    @Published var extraBuildFolders: [String] = [] {
        didSet {
            defaults.set(extraBuildFolders, forKey: "BuildSearchFolders")
            watchBuildFolders()
        }
    }
    var isBuildRescanScheduled = false
    /// New builds the user chose to ignore (until the app is built again).
    @Published var ignoredBuildKeys: Set<String> = []
    /// A newer build of the chosen app, offered in a banner. Never installed automatically.
    var newBuildBanner: BuildCandidate? {
        NewBuildRule.banner(builds: recentBuilds, selected: appInfo, ignored: ignoredBuildKeys)
    }
    lazy var buildWatcher = BuildWatcher { [weak self] in self?.rescanBuilds() }
    /// The current or last batch install.
    @Published private(set) var batch: BatchRun?
    /// The last batch's app and devices, for "Install Again" (⌘R).
    @Published var lastBatch: LastBatch? {
        didSet { defaults.set(lastBatch?.encoded(), forKey: "LastBatch") }
    }
    var isInstalling: Bool { batch?.isBusy ?? false }
    /// Which checked devices the next batch installs to or skips, and why Install may be disabled.
    var plan: BatchPlan {
        BatchPlanner.plan(checked: checkedDeviceIDs, devices: devices, appURL: appURL, app: appInfo,
                          profile: appProfile, overrides: preflightOverrides, isBusy: isInstalling)
    }

    // Queue & buffer for handling logs
    private let logQueue = DispatchQueue(label: "Trident.logQueue")
    private var pendingLog: [LogLine] = []
    private var isFlushScheduled: Bool = false
    // Maximum number of log lines kept
    private let maxLogLines = 2000

    let devicectl = DevicectlBackend()
    let iosDeploy = IOSDeployBackend()
    lazy var engine: BatchEngine = makeEngine()

    private func makeEngine() -> BatchEngine {
        let devicectl = devicectl
        let iosDeploy = iosDeploy
        let engine = BatchEngine(
            backendFor: { device in
                if device.backend == .devicectl { return devicectl }
                return iosDeploy
            },
            logFor: { [weak self] device in
                guard let self else { return { _ in } }
                return self.logSink(for: device)
            }
        )
        engine.onChange = { [weak self] batch in self?.batch = batch }
        engine.onFinish = { [weak self] batch in self?.batchFinished(batch) }
        return engine
    }

    // Recent 5 Apps
    @Published var recentAppURLs: [URL] = []

    // UserDefaults key
    private let lastAppPathKey = "LastAppBundlePath"
    private let recentAppsKey  = "RecentAppBundlePaths"
    
    // MARK: - Init

    /// - Parameter settings: nil chooses the standard defaults in the app and a throwaway
    ///   store when the app hosts the unit tests.
    init(settings: SettingsStore? = nil) {
        let settings = settings ?? (SettingsStore.isTestHost ? .temporary(name: "io.github.g761007.trident-ios.testhost") : .standard)
        self.settings = settings
        let importReport = settings.suiteName == nil
            ? LegacyImport.run(legacy: LegacyImport.readLegacyDomain(named: Self.legacyDomainName), into: settings.defaults)
            : nil
        let defaults = settings.defaults
        checkedDeviceIDs = Set(defaults.stringArray(forKey: "CheckedDeviceIDs") ?? [])
        launchAfterInstall = defaults.bool(forKey: "LaunchAfterInstall")
        groups = GroupRules.decode(defaults.data(forKey: "DeviceGroups"))
        extraBuildFolders = defaults.stringArray(forKey: "BuildSearchFolders") ?? []
        lastBatch = LastBatch.decode(defaults.data(forKey: "LastBatch"))
        if let importReport { logImport(importReport) }
        loadRecentApps()
        loadLastAppURL()
    }

    /// The AppDeployX 1.2 domain to import from. Debug builds accept `-LegacyImportDomain <name>`
    /// so the import can be tried on a test domain instead of the real one.
    private static var legacyDomainName: String {
        #if DEBUG
        if let name = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)["LegacyImportDomain"] as? String {
            return name
        }
        #endif
        return LegacyImport.legacyDomain
    }

    private func logImport(_ report: LegacyImport.Report) {
        if !report.copied.isEmpty {
            appendLog("Imported AppDeployX 1.2 settings: \(report.copied.joined(separator: ", ")) (\(report.groupCount) group(s)).")
        }
        if !report.rejected.isEmpty {
            appendLog("Did not import unreadable AppDeployX 1.2 settings: \(report.rejected.joined(separator: ", ")).")
        }
    }

    private func loadLastAppURL() {
        guard let path = defaults.string(forKey: lastAppPathKey) else { return }
        
        let url = URL(fileURLWithPath: path)
        let fm = FileManager.default
        
        if fm.fileExists(atPath: path), url.pathExtension == "app" {
            self.appURL = url
            appendLog("Loaded last selected App: \(path)")
        } else {
            defaults.removeObject(forKey: lastAppPathKey)
        }
    }
    
    private func saveLastAppURL() {
        if let url = appURL {
            defaults.set(url.path, forKey: lastAppPathKey)
        } else {
            defaults.removeObject(forKey: lastAppPathKey)
        }
    }
    
    private func loadRecentApps() {
        guard let paths = defaults.array(forKey: recentAppsKey) as? [String] else { return }
        
        let fm = FileManager.default
        let urls = paths
            .filter { !$0.isEmpty }
            .map { URL(fileURLWithPath: $0) }
            .filter { $0.pathExtension == "app" && fm.fileExists(atPath: $0.path) }
        
        self.recentAppURLs = Array(urls.prefix(5))
    }
    
    private func saveRecentApps() {
        let paths = recentAppURLs.map { $0.path }
        defaults.set(paths, forKey: recentAppsKey)
    }
    
    private func addRecentApp(_ url: URL) {
        guard url.pathExtension == "app" else { return }
        
        // Remove existing path if present
        recentAppURLs.removeAll { $0.path == url.path }
        // Insert at the beginning
        recentAppURLs.insert(url, at: 0)
        // Keep only 5 items
        if recentAppURLs.count > 5 {
            recentAppURLs = Array(recentAppURLs.prefix(5))
        }
        saveRecentApps()
    }
    
    // MARK: - Log
    
    func appendLog(_ text: String, device: Device? = nil) {
        let lines = LogLine.lines(text, deviceID: device?.id, deviceName: device?.name)
        logQueue.async { [weak self] in
            guard let self = self else { return }
            self.pendingLog += lines
            
            // Schedule flush if not already scheduled
            if !self.isFlushScheduled {
                self.isFlushScheduled = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
                    self?.flushPendingLog()
                }
            }
        }
    }
    
    private func flushPendingLog() {
        logQueue.async { [weak self] in
            guard let self = self else { return }
            let chunk = self.pendingLog
            self.pendingLog = []
            self.isFlushScheduled = false
            
            guard !chunk.isEmpty else { return }
            
            DispatchQueue.main.async {
                // Keep only the last maxLogLines lines to prevent unlimited growth
                self.logLines = LogLine.appending(chunk, to: self.logLines, limit: self.maxLogLines)
            }
        }
    }
    
    func copyLog() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(visibleLogText, forType: .string)
    }

    func selectApp(_ url: URL, source: String) {
        guard url.pathExtension == "app" else {
            appendLog("Not an .app bundle: \(url.path)")
            return
        }
        appURL = url
        appendLog("Selected App (\(source)): \(url.path)")
    }

    func clearLog() {
        logQueue.async { [weak self] in
            guard let self = self else { return }
            self.pendingLog = []
            self.isFlushScheduled = false
        }
        DispatchQueue.main.async {
            self.logLines = []
        }
    }
    
    // MARK: - Refresh Devices

    /// Hidden override: `defaults write io.github.g761007.trident-ios ForceBackend ios-deploy|devicectl`
    private let forceBackendKey = "ForceBackend"

    /// Log callback safe to call from any thread.
    var logSink: LogSink {
        { @Sendable [weak self] text in
            DispatchQueue.main.async { self?.appendLog(text) }
        }
    }

    /// Log callback for one device: lines are prefixed with its name and can be filtered.
    func logSink(for device: Device) -> LogSink {
        { @Sendable [weak self] text in
            DispatchQueue.main.async { self?.appendLog(text, device: device) }
        }
    }

    func refreshDevices() {
        guard !isRefreshing, !isInstalling else { return }
        isRefreshing = true
        appendLog("=== Refresh devices ===")

        let devicectl = devicectl
        let iosDeploy = iosDeploy
        let force = BackendSelector.forcedBackend(defaults.string(forKey: forceBackendKey))
        if let force {
            appendLog("ForceBackend override active: \(force.displayName)")
        }

        Task {
            defer { isRefreshing = false }
            // Listed even when ios-deploy is forced, so Wi-Fi devices can be shown as blocked.
            async let devicectlList = list(devicectl, skip: false)
            async let iosDeployList = list(iosDeploy, skip: force == .devicectl)
            let (fromDevicectl, fromIOSDeploy) = await (devicectlList, iosDeployList)

            if fromDevicectl == nil && fromIOSDeploy == nil {
                appendLog("ERROR: No usable install tool. Install Xcode (recommended, provides devicectl) or run: brew install ios-deploy")
            }
            let merged = BackendSelector.merge(devicectl: fromDevicectl, iosDeploy: fromIOSDeploy, force: force)
            // Checks are never changed by a refresh (1.3: nothing is checked automatically).
            devices = merged

            if merged.isEmpty {
                appendLog("No physical devices found.")
            } else {
                appendLog("Found \(merged.count) device(s).")
                for device in merged {
                    appendLog("  \(device.name) · iOS \(device.osVersion) · \(device.connection.displayName) · \(device.backend.displayName)")
                }
            }
        }
    }

    /// Lists devices with one backend; nil when the tool is missing, skipped or failed.
    private func list(_ backend: some DeviceBackend, skip: Bool) async -> [Device]? {
        guard !skip else { return nil }
        guard await backend.isAvailable() else {
            if backend.kind == .devicectl {
                appendLog("devicectl not found. Install Xcode to use devicectl; falling back to ios-deploy.")
            }
            return nil
        }
        do {
            return try await backend.listDevices(log: logSink)
        } catch {
            appendLog("\(backend.kind.displayName) could not list devices:")
            logFailure(error)
            return nil
        }
    }

    func logFailure(_ error: Error) {
        BatchEngine.logFailure(error) { appendLog($0) }
    }

    // MARK: - Open Build Folder
    
    func openBuildFolder() {
        let fm = FileManager.default
        
        if let appURL = appURL {
            // If .app is selected, open the folder containing it
            let folderURL = appURL.deletingLastPathComponent()
            NSWorkspace.shared.activateFileViewerSelecting([folderURL])
            appendLog("Opening folder containing App: \(folderURL.path)")
        } else {
            // If no .app selected, open Xcode DerivedData root
            let derivedDataPath = ("~/Library/Developer/Xcode/DerivedData" as NSString).expandingTildeInPath
            if fm.fileExists(atPath: derivedDataPath) {
                let url = URL(fileURLWithPath: derivedDataPath, isDirectory: true)
                NSWorkspace.shared.open(url)
                appendLog("Opening Xcode DerivedData folder: \(derivedDataPath)")
            } else {
                appendLog("DerivedData folder not found: \(derivedDataPath)")
            }
        }
    }
}
