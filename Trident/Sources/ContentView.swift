//
//  ContentView.swift
//  Trident
//
//  Created by Daniel Hsieh on 2025/11/19.
//

import SwiftUI
import AppKit

struct ContentView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        NavigationSplitView {
            SidebarView()
                .navigationSplitViewColumnWidth(min: 240, ideal: 280, max: 400)
        } detail: {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        if let build = state.newBuildBanner {
                            NewBuildBanner(build: build)
                        }
                        AppCardView()
                        if let batch = state.batch {
                            Divider()
                            BatchResultView(batch: batch)
                        }
                    }
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                Divider()
                LogDrawer()
            }
        }
        .onAppear {
            // The unit tests' host never lists devices.
            guard !SettingsStore.isTestHost else { return }
            // Auto-refresh devices on appear
            state.refreshDevices()
            state.rescanBuilds()
            state.watchBuildFolders()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            NSApp.dockTile.badgeLabel = nil
            state.rescanBuilds()
        }
    }
}

/// One device's install state.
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
