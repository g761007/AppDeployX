//
//  SidebarView.swift
//  AppDeployX
//

import SwiftUI

/// Left column: the devices to install to, each with a checkbox.
struct SidebarView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        List {
            Section {
                if state.devices.isEmpty {
                    Text(state.isRefreshing ? "Looking for devices…" : "No devices. Connect an iPhone or iPad with a cable, unlock it and tap Trust.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                ForEach(state.devices) { device in
                    DeviceRow(device: device)
                }
            } header: {
                HStack {
                    Text("Devices")
                    Spacer()
                    if state.isRefreshing {
                        ProgressView().controlSize(.small)
                    } else {
                        Button {
                            state.refreshDevices()
                        } label: {
                            Image(systemName: "arrow.clockwise")
                        }
                        .buttonStyle(.borderless)
                        .disabled(state.isInstalling)
                        .help(state.isInstalling ? "Refresh is available when the install finishes." : "Refresh devices")
                        .accessibilityLabel("Refresh devices")
                    }
                }
            }
        }
        .listStyle(.sidebar)
    }
}

struct DeviceRow: View {
    @EnvironmentObject var state: AppState
    let device: Device

    private var isChecked: Binding<Bool> {
        Binding(get: { state.checkedDeviceIDs.contains(device.id) },
                set: { _ in state.toggleChecked(device) })
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            // Checks may change during a batch; they only affect the next one.
            Toggle(isOn: isChecked) { EmptyView() }
                .toggleStyle(.checkbox)
                .labelsHidden()
                .accessibilityLabel("Install to \(device.name)")

            VStack(alignment: .leading, spacing: 2) {
                Text(device.name)
                HStack(spacing: 6) {
                    Text("iOS \(device.osVersion)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Tag(text: device.connection.displayName,
                        systemImage: device.connection == .wifi ? "wifi" : "cable.connector")
                    Tag(text: device.backend.displayName, systemImage: nil)
                }
                note
            }
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
        .onTapGesture { state.toggleChecked(device) }
    }

    @ViewBuilder
    private var note: some View {
        if let warning = InstallGate.deviceBlockReason(device) {
            Label(warning, systemImage: "exclamationmark.triangle.fill")
                .font(.caption)
                .foregroundStyle(.orange)
                .fixedSize(horizontal: false, vertical: true)
        } else if let app = state.appInfo, let problem = Preflight.problem(device: device, app: app) {
            VStack(alignment: .leading, spacing: 2) {
                Label(problem, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
                Toggle("Install anyway", isOn: Binding(
                    get: { state.preflightOverrides.contains(device.id) },
                    set: { if $0 { state.preflightOverrides.insert(device.id) } else { state.preflightOverrides.remove(device.id) } }))
                    .toggleStyle(.checkbox)
                    .font(.caption)
            }
        } else if device.connection == .wifi && !device.isConnected {
            Text("Connects over Wi-Fi when you install")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }
}
