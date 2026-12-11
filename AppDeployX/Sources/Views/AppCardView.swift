//
//  AppCardView.swift
//  AppDeployX
//

import SwiftUI
import UniformTypeIdentifiers
import AppKit

/// The chosen .app (drop zone, chooser, recent apps) and the Install controls.
struct AppCardView: View {
    @EnvironmentObject var state: AppState
    @State private var isTargeted = false
    @State private var isChoosingApp = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("App Bundle")
                    .font(.headline)
                Spacer()
                Button("Open Build Folder") {
                    state.openBuildFolder()
                }
            }

            dropZone

            installControls

            RecentBuildsView()

            recentApps
        }
    }

    private var dropZone: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8)
                .stroke(isTargeted ? Color.accentColor : Color.gray.opacity(0.4),
                        style: StrokeStyle(lineWidth: 2, dash: [6]))

            VStack(spacing: 6) {
                if let url = state.appURL {
                    HStack(spacing: 12) {
                        Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 48, height: 48)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(state.appInfo?.displayName ?? url.deletingPathExtension().lastPathComponent)
                                .font(.title3)
                            Text(appDetails)
                                .font(.callout)
                                .foregroundStyle(.secondary)
                            Text(url.path)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                        Spacer()
                    }
                }
                HStack(spacing: 8) {
                    Text(state.appURL == nil ? "Drop an .app here, or" : "Drop another .app, or")
                        .font(.subheadline)
                    Button("Choose…") {
                        isChoosingApp = true
                    }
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
        .frame(minHeight: 110)
    }

    /// "9.2.2 (1430) · com.example.app · built 11:58"
    private var appDetails: String {
        guard let info = state.appInfo else { return "Info.plist could not be read" }
        var parts = [info.versionText, info.bundleIdentifier].compactMap { $0 }
        if let date = info.buildDate {
            parts.append("built \(date.formatted(date: .abbreviated, time: .shortened))")
        }
        return parts.joined(separator: " · ")
    }

    private var installControls: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                Button {
                    state.installBatch()
                } label: {
                    Text(installTitle)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
                .disabled(state.plan.disabledReason != nil)

                if let last = state.lastBatch {
                    Button("Install Again") {
                        state.installAgain()
                    }
                    .controlSize(.large)
                    .keyboardShortcut("r", modifiers: .command)
                    .disabled(state.installAgainUnavailableReason != nil)
                    .help(state.installAgainUnavailableReason
                          ?? "Install \(last.appURL.lastPathComponent) again to the \(last.deviceIDs.count) device(s) of the last batch (⌘R).")
                }

                Toggle("Launch after install", isOn: $state.launchAfterInstall)
                    .disabled(state.isInstalling)
                    .help("Open the app on each device after a successful install. Needs devicectl (not available with ios-deploy).")

                if state.isInstalling {
                    Button("Cancel All", role: .cancel) {
                        state.cancelAll()
                    }
                    .keyboardShortcut(".", modifiers: .command)
                }
            }

            if let group = state.activeGroup {
                Label("Group: \(group.name)", systemImage: "person.2")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            if let reason = state.plan.disabledReason, !state.isInstalling {
                Text(reason)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var installTitle: String {
        let count = state.plan.queuedCount
        switch count {
        case 0: return "Install"
        case 1: return "Install to \(state.plan.jobs.first { $0.state == .queued }?.device.name ?? "1 device")"
        default: return "Install to \(count) devices"
        }
    }

    @ViewBuilder
    private var recentApps: some View {
        if !state.recentAppURLs.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text("Recent Apps")
                    .font(.subheadline)

                ForEach(state.recentAppURLs, id: \.self) { url in
                    Button {
                        state.selectApp(url, source: "recent")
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
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            Spacer()
                        }
                        .padding(6)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Color.gray.opacity(0.1)))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(state.isInstalling)
                }
            }
        }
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
}
