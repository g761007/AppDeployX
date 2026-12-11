//
//  AppState.swift
//  AppDeployX
//
//  Created by Daniel Hsieh on 2025/11/19.
//

import SwiftUI
import Combine
import AppKit

class AppState: ObservableObject {
    @Published var devices: [Device] = []
    @Published var selectedDeviceID: String?
    var selectedDevice: Device? { devices.first { $0.id == selectedDeviceID } }
    @Published var appURL: URL? {
        didSet {
            saveLastAppURL()
            if let url = appURL {
                addRecentApp(url)
            }
        }
    }
    @Published var launchAfterInstall: Bool = UserDefaults.standard.bool(forKey: "LaunchAfterInstall") {
        didSet { UserDefaults.standard.set(launchAfterInstall, forKey: "LaunchAfterInstall") }
    }
    @Published var logText: String = ""
    @Published var isRefreshing: Bool = false
    @Published private(set) var phase: InstallPhase = .idle
    /// The device of the running install (used for the slow Wi-Fi hint).
    @Published private(set) var activeInstallDevice: Device?
    var isInstalling: Bool { phase.isBusy }
    var installBlockReason: String? {
        InstallGate.blockReason(device: selectedDevice, appURL: appURL, isBusy: phase.isBusy)
    }
    
    // Queue & buffer for handling logs
    private let logQueue = DispatchQueue(label: "AppDeployX.logQueue")
    private var pendingLog: String = ""
    private var isFlushScheduled: Bool = false
    // Maximum log length (adjustable as needed)
    private let maxLogLength = 20000
    
    // Currently running installation
    private var installTask: Task<Void, Never>?
    // Set when the user presses Cancel; decides the final phase regardless of exit code
    private var didCancel = false
    
    // Recent 5 Apps
    @Published var recentAppURLs: [URL] = []

    // UserDefaults key
    private let lastAppPathKey = "LastAppBundlePath"
    private let recentAppsKey  = "RecentAppBundlePaths"
    
    // MARK: - Init
    init() {
        loadRecentApps()
        loadLastAppURL()
    }
    
    private func loadLastAppURL() {
        let defaults = UserDefaults.standard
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
        let defaults = UserDefaults.standard
        if let url = appURL {
            defaults.set(url.path, forKey: lastAppPathKey)
        } else {
            defaults.removeObject(forKey: lastAppPathKey)
        }
    }
    
    private func loadRecentApps() {
        let defaults = UserDefaults.standard
        guard let paths = defaults.array(forKey: recentAppsKey) as? [String] else { return }
        
        let fm = FileManager.default
        let urls = paths
            .filter { !$0.isEmpty }
            .map { URL(fileURLWithPath: $0) }
            .filter { $0.pathExtension == "app" && fm.fileExists(atPath: $0.path) }
        
        self.recentAppURLs = Array(urls.prefix(5))
    }
    
    private func saveRecentApps() {
        let defaults = UserDefaults.standard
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
    
    func appendLog(_ text: String) {
        logQueue.async { [weak self] in
            guard let self = self else { return }
            self.pendingLog += text + "\n"
            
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
            self.pendingLog = ""
            self.isFlushScheduled = false
            
            guard !chunk.isEmpty else { return }
            
            DispatchQueue.main.async {
                // Append chunk to logText
                self.logText.append(contentsOf: chunk)
                
                // Keep only the last maxLogLength characters to prevent unlimited growth
                if self.logText.count > self.maxLogLength {
                    let overflow = self.logText.count - self.maxLogLength
                    let index = self.logText.index(self.logText.startIndex, offsetBy: overflow)
                    self.logText.removeSubrange(self.logText.startIndex..<index)
                }
            }
        }
    }
    
    func copyLog() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(logText, forType: .string)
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
            self.pendingLog = ""
            self.isFlushScheduled = false
        }
        DispatchQueue.main.async {
            self.logText = ""
        }
    }
    
    // MARK: - Refresh Devices

    private let devicectl = DevicectlBackend()
    private let iosDeploy = IOSDeployBackend()
    /// Hidden override: `defaults write com.tw.AppDeployX ForceBackend ios-deploy|devicectl`
    private let forceBackendKey = "ForceBackend"

    /// Log callback safe to call from any thread.
    private var logSink: LogSink {
        { @Sendable [weak self] text in
            DispatchQueue.main.async { self?.appendLog(text) }
        }
    }

    func refreshDevices() {
        guard !isRefreshing, !phase.isBusy else { return }
        isRefreshing = true
        appendLog("=== Refresh devices ===")

        let devicectl = devicectl
        let iosDeploy = iosDeploy
        let force = BackendSelector.forcedBackend(UserDefaults.standard.string(forKey: forceBackendKey))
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
            selectedDeviceID = InstallGate.nextSelection(previousID: selectedDeviceID, devices: merged)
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

    private func backend(for device: Device) -> any DeviceBackend {
        device.backend == .devicectl ? devicectl : iosDeploy
    }

    private func logFailure(_ error: Error) {
        if let error = error as? DeployError {
            appendLog("ERROR: \(error.title)")
            appendLog(error.recovery)
            if !error.raw.isEmpty { appendLog(error.raw) }
        } else {
            appendLog("ERROR: \(error.localizedDescription)")
        }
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
    
    // MARK: - Install

    private func send(_ event: InstallEvent) {
        phase = InstallPhase.reduce(phase, event, didCancel: didCancel, now: Date())
    }

    func installApp() {
        guard !phase.isBusy else { return }
        guard let appURL = appURL else {
            appendLog("Please select an .app file first.")
            return
        }
        guard let device = selectedDevice else {
            appendLog("Please select a device first.")
            return
        }
        if let reason = installBlockReason {
            appendLog(reason)
            return
        }

        didCancel = false
        send(.started(device: device.name))
        appendLog("=== Install to \(device.name) [\(device.id)] via \(device.backend.displayName), \(device.connection.displayName) ===")
        appendLog("App: \(appURL.path)")

        let backend = backend(for: device)
        activeInstallDevice = device
        installTask = Task {
            do {
                try await backend.install(appURL: appURL, on: device, log: logSink)
                send(.installSucceeded)
                if case .succeeded = phase, launchAfterInstall, backend.supportsLaunch {
                    await launch(appURL: appURL, on: device, with: backend)
                }
            } catch {
                if !didCancel { logFailure(error) }
                send(.installFailed(error as? DeployError ?? DeployError(
                    kind: .unknown, title: "Install failed", recovery: "See the log for details.",
                    raw: error.localizedDescription)))
            }
            switch phase {
            case .succeeded(_, _, .launched): appendLog("=== Install succeeded, app launched ===")
            case .succeeded(_, _, .failed): appendLog("=== Install succeeded, launch failed ===")
            case .succeeded: appendLog("=== Install succeeded ===")
            case .cancelled: appendLog("=== Install cancelled ===")
            default: appendLog("=== Install failed ===")
            }
            installTask = nil
            activeInstallDevice = nil
        }
    }

    private func launch(appURL: URL, on device: Device, with backend: any DeviceBackend) async {
        send(.launchStarted)
        do {
            let info = try AppBundleInfo.read(appURL: appURL)
            appendLog("Launching \(info.bundleIdentifier)…")
            try await backend.launch(bundleID: info.bundleIdentifier, on: device, log: logSink)
            send(.launchSucceeded)
        } catch {
            logFailure(error)
            send(.launchFailed(error as? DeployError ?? DeployError(
                kind: .unknown, title: "Launch failed", recovery: "Launch the app on the device by hand.",
                raw: error.localizedDescription)))
        }
    }

    // MARK: - Cancel Install

    func cancelInstall() {
        guard phase.isBusy, phase != .cancelling, let installTask else {
            appendLog("No installation in progress to cancel.")
            return
        }
        appendLog("=== Cancel install requested ===")
        didCancel = true
        send(.cancelRequested)
        installTask.cancel()   // Terminates the running tool; phase becomes .cancelled when it exits
    }

}
