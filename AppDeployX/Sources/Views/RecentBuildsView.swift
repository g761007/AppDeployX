//
//  RecentBuildsView.swift
//  AppDeployX
//

import SwiftUI
import AppKit
import UniformTypeIdentifiers

/// The newest device builds Xcode made, across all projects; click one to choose it.
struct RecentBuildsView: View {
    @EnvironmentObject var state: AppState
    @State private var isAddingFolder = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Recent Xcode Builds")
                    .font(.subheadline)
                Spacer()
                Menu {
                    Button("Add Search Folder…") { isAddingFolder = true }
                    if !state.extraBuildFolders.isEmpty {
                        Section("Remove Folder") {
                            ForEach(state.extraBuildFolders, id: \.self) { path in
                                Button(path) { state.removeBuildFolder(path) }
                            }
                        }
                    }
                } label: {
                    Image(systemName: "folder.badge.plus")
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .help("Search another folder for builds (DerivedData is always searched)")
                .accessibilityLabel("Build search folders")
                Button {
                    state.rescanBuilds()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.borderless)
                .help("Scan for builds again")
                .accessibilityLabel("Scan for builds again")
            }

            if state.recentBuilds.isEmpty {
                Text("No device builds found. Build a scheme for a connected device or Any iOS Device in Xcode.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            ForEach(state.recentBuilds) { build in
                BuildRow(build: build, isSelected: state.appURL?.standardizedFileURL == build.appURL.standardizedFileURL)
            }
        }
        .fileImporter(isPresented: $isAddingFolder, allowedContentTypes: [.folder]) { result in
            if case .success(let url) = result { state.addBuildFolder(url) }
        }
    }
}

struct BuildRow: View {
    @EnvironmentObject var state: AppState
    let build: BuildCandidate
    let isSelected: Bool

    var body: some View {
        Button {
            state.selectBuild(build)
        } label: {
            HStack(spacing: 8) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: build.appURL.path))
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 24, height: 24)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(build.name).font(.callout)
                        if let version = build.info.versionText {
                            Text(version).font(.caption).foregroundStyle(.secondary)
                        }
                        Tag(text: build.configuration, systemImage: nil)
                    }
                    Text("\(build.projectName) · \(build.buildDate.formatted(.relative(presentation: .named)))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark").foregroundStyle(Color.accentColor)
                }
            }
            .padding(6)
            .background(RoundedRectangle(cornerRadius: 6).fill(isSelected ? Color.accentColor.opacity(0.15) : Color.gray.opacity(0.1)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(state.isInstalling)
        .help(build.appURL.path)
    }
}
