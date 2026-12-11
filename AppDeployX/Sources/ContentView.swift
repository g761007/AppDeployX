//
//  ContentView.swift
//  AppDeployX
//
//  Created by Daniel Hsieh on 2025/11/19.
//

import SwiftUI
import UniformTypeIdentifiers
import AppKit


struct ContentView: View {
    @EnvironmentObject var state: AppState
    @State private var isTargeted = false
    @State private var isChoosingApp = false
    private let logBottomID = "LOG_BOTTOM"
    
    var body: some View {
        VStack(spacing: 0) {
            // Top section: left and right panels
            HStack(spacing: 0) {
                // Left side: device list
                deviceListView()
                    .frame(minWidth: 250)
                
                // Divider
                Divider()
                
                // Right side: App selection + installation
                appInstallView()
                    .frame(minWidth: 400)
            }
            .frame(maxHeight: .infinity)
            
            // Divider
            Divider()
            
            // Bottom section: Log view
            logView()
                .frame(height: 200)
        }
        .onAppear {
            // Auto-refresh devices on appear
            state.refreshDevices()
        }
    }
    
    // MARK: - Left Side: Device List
    
    @ViewBuilder
    private func deviceListView() -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Connected Devices")
                    .font(.headline)
                Spacer()
                Button {
                    state.refreshDevices()
                } label: {
                    if state.isRefreshing {
                        ProgressView()
                            .scaleEffect(0.7)
                    } else {
                        Text("Refresh")
                    }
                }
                .disabled(state.isRefreshing || state.isInstalling)
            }
            .padding([.top, .horizontal])
            
            List {
                ForEach(state.devices) { device in
                    DeviceRow(
                        device: device,
                        isSelected: state.checkedDeviceIDs.contains(device.id)
                    )
                    .contentShape(Rectangle()) // Make entire row tappable
                    .onTapGesture {
                        // Checks may change during a batch; they only affect the next one.
                        state.toggleChecked(device)
                    }
                }
            }
            .listStyle(.plain)
        }
    }
    
    // MARK: - Right Side: App Selection + Installation
    
    @ViewBuilder
    private func appInstallView() -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("App Bundle")
                    .font(.headline)
                Spacer()
                Button("Open Build Folder") {
                    state.openBuildFolder()
                }
            }
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .stroke(isTargeted ? Color.accentColor : Color.gray.opacity(0.4),
                            style: StrokeStyle(lineWidth: 2, dash: [6]))
                
                VStack(spacing: 8) {
                    HStack(spacing: 8) {
                        Text("Drop an .app here, or")
                            .font(.subheadline)
                        Button("Choose…") {
                            isChoosingApp = true
                        }
                    }
                    
                    if let url = state.appURL {
                        // App icon
                        Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 64, height: 64)
                            .shadow(radius: 2)
                        
                        // File name (prominent)
                        Text(url.lastPathComponent)
                            .font(.subheadline)
                        
                        // Full path
                        Text(url.path)
                            .font(.footnote)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 8)
                    } else {
                        Text("No App selected yet")
                            .font(.footnote)
                            .foregroundColor(.secondary)
                    }
                }
                .padding()
            }
            .dropDestination(for: URL.self) { urls, _ in
                handleDrop(urls)
            } isTargeted: { isTargeted = $0 }
            .fileImporter(isPresented: $isChoosingApp, allowedContentTypes: [.applicationBundle]) { result in
                switch result {
                case .success(let url): state.selectApp(url, source: "chooser")
                case .failure(let error): state.appendLog("Choose failed: \(error.localizedDescription)")
                }
            }
            .frame(height: 140)
            
            HStack(spacing: 12) {
                Button {
                    state.installBatch()
                } label: {
                    Text(state.plan.queuedCount > 0 ? "Install to \(state.plan.queuedCount) device(s)" : "Install")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
                .disabled(state.plan.disabledReason != nil)

                Toggle("Launch after install", isOn: $state.launchAfterInstall)
                    .disabled(state.isInstalling)
                    .help("Open the app on each device after a successful install. Needs devicectl (not available with ios-deploy).")

                if state.isInstalling {
                    Button("Cancel All", role: .cancel) {
                        state.cancelAll()
                    }
                }
            }

            if let reason = state.plan.disabledReason, !state.isInstalling {
                Text(reason)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            if let batch = state.batch {
                ForEach(batch.jobs) { job in
                    HStack(alignment: .top) {
                        Text(job.device.name).bold()
                        switch job.state {
                        case .queued:
                            Text("Waiting…").foregroundStyle(.secondary)
                        case .skipped(let reason, _):
                            Label("Skipped: \(reason)", systemImage: "forward.circle")
                                .foregroundStyle(.secondary)
                        case .active(let phase):
                            InstallStatusView(phase: phase, isWiFi: job.device.connection == .wifi)
                        }
                        Spacer()
                        if job.isBusy, job.phase != .cancelling {
                            Button("Cancel") { state.cancelInstall(deviceID: job.id) }
                        }
                    }
                }
            }

            // Recent Apps section
            if !state.recentAppURLs.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Recent 5 Apps")
                        .font(.subheadline)
                    
                    ForEach(state.recentAppURLs, id: \.self) { url in
                        Button {
                            state.appURL = url
                            state.appendLog("Selected App (recent): \(url.path)")
                        } label: {
                            HStack(alignment: .center, spacing: 8) {
                                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .frame(width: 24, height: 24)
                                
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(url.lastPathComponent)
                                        .font(.caption)
                                    Text(url.path)
                                        .font(.caption2)
                                        .foregroundColor(.secondary)
                                        .lineLimit(1)
                                }
                                
                                Spacer()
                            }
                            .padding(6)
                            .background(
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(Color.gray.opacity(0.1))
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            
            Spacer()
        }
        .padding()
    }
    
    /// Accepts the first dropped .app; returns false (rejecting the drop) otherwise.
    private func handleDrop(_ urls: [URL]) -> Bool {
        guard let url = urls.first(where: { $0.pathExtension == "app" }) else {
            if let first = urls.first {
                state.appendLog("Dropped file is not an .app: \(first.path)")
            }
            return false
        }
        state.selectApp(url, source: "drop")
        return true
    }
    
    // MARK: - Bottom: Log View
    
    @ViewBuilder
    private func logView() -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Log")
                    .font(.headline)
                Spacer()
                Button {
                    state.copyLog()
                } label: {
                    Label("Copy", systemImage: "doc.on.doc")
                }
                .disabled(state.logLines.isEmpty)
                Button("Clear") {
                    state.clearLog()
                }
            }
            
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(state.logLines.isEmpty ? "No logs yet" : state.visibleLogText)
                            .font(.system(.footnote, design: .monospaced))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 4)
                        
                        // Bottom anchor for auto-scrolling
                        Color.clear
                            .frame(height: 0)
                            .id(logBottomID)
                    }
                }
                .background(Color(NSColor.textBackgroundColor))
                .cornerRadius(4)
                // Auto-scroll to bottom when logText changes
                .onChange(of: state.logLines, {
                    guard !state.logLines.isEmpty else { return }
                    // Defer to next runloop to avoid layout conflicts
                    DispatchQueue.main.async {
                        withAnimation(nil) {
                            proxy.scrollTo(logBottomID, anchor: .bottom)
                        }
                    }
                })
            }
        }
        .padding(8)
    }
    
}

struct DeviceRow: View {
    let device: Device
    let isSelected: Bool
    
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            if isSelected {
                Image(systemName: "checkmark.square.fill")
                    .imageScale(.small)
            } else {
                Image(systemName: "square")
                    .imageScale(.small)
                    .opacity(0.3)
            }
            
            VStack(alignment: .leading, spacing: 2) {
                Text(device.name)
                    .font(.body)
                HStack(spacing: 6) {
                    Text("iOS \(device.osVersion)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Tag(text: device.connection.displayName,
                        systemImage: device.connection == .wifi ? "wifi" : "cable.connector")
                    Tag(text: device.backend.displayName, systemImage: nil)
                }
                if let warning = InstallGate.deviceBlockReason(device) {
                    Label(warning, systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                } else if device.connection == .wifi && !device.isConnected {
                    Text("Connects over Wi-Fi when you install")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                Text(device.id)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
        .padding(6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(isSelected ? Color.accentColor.opacity(0.2) : Color.clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(isSelected ? Color.accentColor : Color.clear, lineWidth: 1)
        )
    }
}

/// Shows the current or last install result below the Install button.
struct InstallStatusView: View {
    let phase: InstallPhase
    var isWiFi = false
    /// After this many seconds on Wi-Fi, suggest USB.
    private let slowWiFiSeconds: TimeInterval = 30

    var body: some View {
        switch phase {
        case .idle:
            EmptyView()
        case .installing(let device, let startedAt):
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    ProgressView().controlSize(.small)
                    Text("Installing to \(device)\(isWiFi ? " over Wi-Fi" : "")…")
                }
                if isWiFi {
                    TimelineView(.periodic(from: startedAt, by: 5)) { context in
                        if context.date.timeIntervalSince(startedAt) >= slowWiFiSeconds {
                            Text("Wi-Fi installs can take several minutes. For a faster install, cancel and connect a USB cable.")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        case .cancelling:
            HStack(spacing: 6) {
                ProgressView().controlSize(.small)
                Text("Cancelling…")
            }
        case .launching(let device):
            HStack(spacing: 6) {
                ProgressView().controlSize(.small)
                Text("Installed. Launching on \(device)…")
            }
        case .succeeded(let device, let date, let launch):
            VStack(alignment: .leading, spacing: 2) {
                Label("\(launch == .launched ? "Installed and launched" : "Installed") on \(device) · \(date.formatted(date: .omitted, time: .shortened))",
                      systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                if case .failed(let error) = launch {
                    Label("Launch failed: \(error.title)", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    Text(error.recovery)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
        case .failed(let error, _):
            VStack(alignment: .leading, spacing: 2) {
                Label(error.title, systemImage: "xmark.octagon.fill")
                    .foregroundStyle(.red)
                Text(error.recovery)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
        case .cancelled:
            Label("Install cancelled", systemImage: "stop.circle")
                .foregroundStyle(.secondary)
        }
    }
}

/// Small capsule label used in device rows.
struct Tag: View {
    let text: String
    let systemImage: String?

    var body: some View {
        HStack(spacing: 3) {
            if let systemImage { Image(systemName: systemImage) }
            Text(text)
        }
        .font(.caption2)
        .padding(.horizontal, 5)
        .padding(.vertical, 1)
        .background(Capsule().fill(Color.secondary.opacity(0.15)))
        .foregroundStyle(.secondary)
    }
}
