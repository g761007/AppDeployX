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
    private let logBottomID = "LOG_BOTTOM"
    
    var body: some View {
        VStack(spacing: 0) {
            // Top section: left and right panels
            HStack(spacing: 0) {
                // Left side: device list
                deviceListView()
                    .frame(minWidth: 250)
                    .border(Color.gray.opacity(0.3))
                
                // Divider
                Divider()
                
                // Right side: App selection + installation
                appInstallView()
                    .frame(minWidth: 400)
                    .border(Color.gray.opacity(0.3))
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
                .disabled(state.isRefreshing)
            }
            .padding([.top, .horizontal])
            
            List {
                ForEach(state.devices) { device in
                    DeviceRow(
                        device: device,
                        isSelected: state.selectedDevice?.id == device.id
                    )
                    .contentShape(Rectangle()) // Make entire row tappable
                    .onTapGesture {
                        state.selectedDevice = device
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
                    Text("Drag & drop .app file here or select from Finder")
                        .font(.subheadline)
                    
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
            .onDrop(of: [UTType.fileURL], isTargeted: $isTargeted) { providers in
                handleDrop(providers: providers)
            }
            .frame(height: 140)
            
            HStack(spacing: 12) {
                Button {
                    state.installApp()
                } label: {
                    Text("Install to Selected Device")
                }
                .disabled(state.isInstalling || state.appURL == nil || state.selectedDevice == nil)

                if state.isInstalling {
                    Button(state.phase == .cancelling ? "Cancelling…" : "Cancel Install", role: .cancel) {
                        state.cancelInstall()
                    }
                    .disabled(state.phase == .cancelling)
                }
            }

            InstallStatusView(phase: state.phase)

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
    
    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, error in
                    if let data = item as? Data,
                       let url = NSURL(absoluteURLWithDataRepresentation: data, relativeTo: nil) as URL? {
                        // Check if it's an .app file
                        if url.pathExtension == "app" {
                            DispatchQueue.main.async {
                                state.appURL = url
                                state.appendLog("Selected App: \(url.path)")
                            }
                        } else {
                            DispatchQueue.main.async {
                                state.appendLog("Dropped file is not an .app: \(url.path)")
                            }
                        }
                    }
                }
                return true
            }
        }
        return false
    }
    
    // MARK: - Bottom: Log View
    
    @ViewBuilder
    private func logView() -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Log")
                    .font(.headline)
                Spacer()
                Button("Clear") {
                    state.clearLog()
                }
            }
            
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(state.logText.isEmpty ? "No logs yet" : state.logText)
                            .font(.system(.footnote, design: .monospaced))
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
                .onChange(of: state.logText, {
                    guard !state.logText.isEmpty else { return }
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
                Image(systemName: "checkmark.circle.fill")
                    .imageScale(.small)
            } else {
                Image(systemName: "circle")
                    .imageScale(.small)
                    .opacity(0.3)
            }
            
            VStack(alignment: .leading, spacing: 2) {
                Text(device.name)
                    .font(.body)
                Text("iOS \(device.osVersion)")
                    .font(.caption)
                    .foregroundColor(.secondary)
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

    var body: some View {
        switch phase {
        case .idle:
            EmptyView()
        case .installing(let device, _):
            HStack(spacing: 6) {
                ProgressView().controlSize(.small)
                Text("Installing to \(device)…")
            }
        case .cancelling:
            HStack(spacing: 6) {
                ProgressView().controlSize(.small)
                Text("Cancelling…")
            }
        case .succeeded(let device, let date):
            Label("Installed on \(device) · \(date.formatted(date: .omitted, time: .shortened))",
                  systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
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
