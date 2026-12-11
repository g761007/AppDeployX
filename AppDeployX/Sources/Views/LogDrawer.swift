//
//  LogDrawer.swift
//  AppDeployX
//

import SwiftUI

/// The log, collapsed to a header line by default; can show one device's lines only.
struct LogDrawer: View {
    @EnvironmentObject var state: AppState
    @AppStorage("LogDrawerExpanded") private var isExpanded = false
    private let logBottomID = "LOG_BOTTOM"

    /// Devices that have log lines, in batch order, for the filter menu.
    private var filterDevices: [Device] {
        state.batch?.jobs.map(\.device) ?? state.devices
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Button {
                    isExpanded.toggle()
                } label: {
                    Label("Log", systemImage: isExpanded ? "chevron.down" : "chevron.right")
                        .font(.headline)
                }
                .buttonStyle(.plain)
                .keyboardShortcut("l", modifiers: [.command, .shift])
                .help(isExpanded ? "Hide the log (⇧⌘L)" : "Show the log (⇧⌘L)")
                Spacer()
                if isExpanded {
                    Picker("Show", selection: $state.logFilterDeviceID) {
                        Text("All devices").tag(String?.none)
                        ForEach(filterDevices) { device in
                            Text(device.name).tag(String?.some(device.id))
                        }
                    }
                    .fixedSize()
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
            }

            if isExpanded {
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
                    .frame(height: 200)
                    .onChange(of: state.logLines) {
                        guard !state.logLines.isEmpty else { return }
                        // Defer to next runloop to avoid layout conflicts
                        DispatchQueue.main.async {
                            withAnimation(nil) {
                                proxy.scrollTo(logBottomID, anchor: .bottom)
                            }
                        }
                    }
                }
            }
        }
        .padding(8)
    }
}
