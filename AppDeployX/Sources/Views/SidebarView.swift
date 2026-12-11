//
//  SidebarView.swift
//  AppDeployX
//

import SwiftUI

/// Left column: device groups, and the devices to install to, each with a checkbox.
struct SidebarView: View {
    @EnvironmentObject var state: AppState
    /// The group being named (new group: nil id) in the name sheet.
    @State private var naming: (id: UUID?, name: String)?

    var body: some View {
        List {
            groupsSection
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
        .alert(naming?.id == nil ? "New Group" : "Rename Group", isPresented: Binding(
            get: { naming != nil }, set: { if !$0 { naming = nil } })) {
            TextField("Name", text: Binding(get: { naming?.name ?? "" }, set: { naming?.name = $0 }))
            Button("Cancel", role: .cancel) { naming = nil }
            Button("Save") {
                if let naming {
                    let name = naming.name.trimmingCharacters(in: .whitespaces)
                    if !name.isEmpty {
                        if let id = naming.id { state.renameGroup(id, to: name) } else { state.createGroup(named: name) }
                    }
                }
                naming = nil
            }
        } message: {
            if naming?.id == nil {
                Text("The group gets the checked devices. Install an app with the group once, and choosing that app checks the group again.")
            }
        }
    }

    private var checkedListedCount: Int {
        state.devices.filter { state.checkedDeviceIDs.contains($0.id) }.count
    }

    private var groupsSection: some View {
        Section {
            if state.groups.isEmpty {
                Text("Check devices, then click + to save them as a group.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            ForEach(state.groups) { group in
                GroupRow(group: group, isActive: state.activeGroupID == group.id)
                    .contentShape(Rectangle())
                    .onTapGesture { state.applyGroup(group) }
                    .contextMenu {
                        Button("Check This Group") { state.applyGroup(group) }
                        Button("Update with Checked Devices") { state.updateGroupMembers(group.id) }
                            .disabled(checkedListedCount == 0)
                        Button("Rename…") { naming = (group.id, group.name) }
                        Divider()
                        Button("Delete Group", role: .destructive) { state.deleteGroup(group.id) }
                    }
            }
        } header: {
            HStack {
                Text("Groups")
                Spacer()
                Button {
                    naming = (nil, "")
                } label: {
                    Image(systemName: "plus")
                }
                .buttonStyle(.borderless)
                .disabled(checkedListedCount == 0)
                .help("New group from the checked devices")
                .accessibilityLabel("New group from the checked devices")
            }
        }
    }
}

struct GroupRow: View {
    @EnvironmentObject var state: AppState
    let group: DeviceGroup
    let isActive: Bool

    var body: some View {
        let offline = GroupRules.offlineMembers(of: group, listed: state.devices)
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Image(systemName: isActive ? "person.2.fill" : "person.2")
                    .foregroundStyle(isActive ? Color.accentColor : .secondary)
                Text(group.name)
                    .fontWeight(isActive ? .semibold : .regular)
                Spacer()
                Text("\(group.members.count - offline.count)/\(group.members.count)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            if !offline.isEmpty {
                Text("Not connected: \(offline.map(\.name).joined(separator: ", "))")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            if !group.bundleIDs.isEmpty {
                Text("Used for: \(group.bundleIDs.sorted().joined(separator: ", "))")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Checks the group's connected devices")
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
