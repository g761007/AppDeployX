//
//  ContentView.swift
//  Trident
//
//  Created by Daniel Hsieh on 2025/11/19.
//

import SwiftUI
import AppKit
import UniformTypeIdentifiers

/// Direction A: the app sidebar, and the app's page with the device table, the log drawer
/// and the fixed target bar at the bottom.
struct ContentView: View {
    @EnvironmentObject var state: AppState
    @State private var isChoosingApp = false

    var body: some View {
        NavigationSplitView(columnVisibility: $state.sidebarVisibility) {
            SidebarView()
                .navigationSplitViewColumnWidth(min: 180, ideal: 196, max: 260)
        } detail: {
            DetailView()
                .navigationTitle(state.currentAppName ?? "Trident")
                .navigationSubtitle(state.versionText)
                .toolbar {
                    ToolbarItemGroup(placement: .primaryAction) {
                        Button {
                            state.refreshDevices()
                        } label: {
                            Label("Refresh Devices", systemImage: "arrow.clockwise")
                        }
                        .disabled(state.isRefreshing || state.isInstalling)
                        .help(Text(state.isInstalling ? "Refresh is available when the install finishes." : "Refresh devices (⇧⌘R)"))
                        Toggle(isOn: $state.isLogShown) {
                            Text("Log")
                        }
                        .help(Text("Show or hide the log (⌥⌘L)"))
                    }
                }
        }
        .fileImporter(isPresented: $isChoosingApp, allowedContentTypes: [.applicationBundle]) { result in
            if case .success(let url) = result { state.selectApp(url, source: "chooser") }
        }
        .onChange(of: state.chooseAppRequest) { isChoosingApp = true }
        .dropDestination(for: URL.self) { urls, _ in
            guard let url = urls.first(where: { $0.pathExtension == "app" }) else { return false }
            state.selectApp(url, source: "drop")
            return true
        }
        .onAppear {
            if state.isFixture, let window = NSApp.windows.first(where: { $0.isVisible }) ?? NSApp.windows.first {
                window.setFrame(NSRect(x: 120, y: 120, width: 900, height: 600), display: true)
            }
            // The unit tests' host and UI fixtures never list devices or scan builds.
            guard !SettingsStore.isTestHost, !state.isFixture else { return }
            state.refreshDevices()
            state.rescanBuilds()
            state.watchBuildFolders()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            NSApp.dockTile.badgeLabel = nil
            guard !state.isFixture else { return }
            state.rescanBuilds()
        }
    }
}

struct DetailView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if state.toolsMissing { ToolsMissingBanner() }
            OtherBatchStrip()
            if let entry = state.currentEntry {
                AppHeaderView(entry: entry)
                DeviceTableView()
                    .frame(maxHeight: .infinity, alignment: .top)
                    .fixedSize(horizontal: false, vertical: !needsScroll)
                lastBatchLine
                Spacer(minLength: 0)
            } else {
                FirstRunView()
                Spacer(minLength: 0)
            }
            if state.isLogShown { LogDrawer() }
            TargetBarView()
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 12)
        .frame(minWidth: 600)
    }

    /// The table grows with its rows until the page is full, then scrolls inside.
    private var needsScroll: Bool { state.tableRows.count > (state.isLogShown ? 5 : 8) }

    /// "Last batch: Lumen (317) · 2 devices: 2 installed · yesterday 18:20" — only when the
    /// table shows no result of this session (spec N-8).
    @ViewBuilder
    private var lastBatchLine: some View {
        if state.pageBatch == nil, let record = state.currentRecord, let app = state.currentAppName {
            let installed = record.results.filter { $0.outcome == .installed }.count
            let builds = record.installedBuilds.map(\.build).joined(separator: ", ")
            let when = record.results.compactMap(\.at).max().map { $0.formatted(.relative(presentation: .named)) }
            if record.results.allSatisfy({ $0.outcome == .imported }) {
                Text("Last batch: \(app) · \(record.results.count) devices (from AppDeployX 1.2, no results)")
                    .font(.callout).foregroundStyle(.secondary)
            } else {
                Text("Last batch: \(app) (\(builds)) · \(record.results.count) devices: \(installed) installed · \(when ?? "")")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
    }
}

/// Small capsule label.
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
