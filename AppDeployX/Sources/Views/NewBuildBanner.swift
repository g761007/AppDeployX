//
//  NewBuildBanner.swift
//  AppDeployX
//

import SwiftUI

/// "New build detected" for the chosen app. Installing needs a click.
struct NewBuildBanner: View {
    @EnvironmentObject var state: AppState
    let build: BuildCandidate

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: "hammer.fill")
                .foregroundStyle(Color.accentColor)
            VStack(alignment: .leading, spacing: 2) {
                Text("New build: \(build.name)\(build.info.versionText.map { " \($0)" } ?? "")")
                    .font(.headline)
                Text("\(build.configuration) · \(build.projectName) · \(build.buildDate.formatted(.relative(presentation: .named)))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if let last = state.lastBatch {
                Button("Install to Last Batch (\(last.deviceIDs.count))") {
                    state.installNewBuildToLastBatch(build)
                }
                .buttonStyle(.borderedProminent)
                .disabled(state.isInstalling)
            }
            Button("Use This Build") { state.selectBuild(build) }
                .disabled(state.isInstalling)
            Button("Ignore") { state.ignoreNewBuild(build) }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.accentColor.opacity(0.12)))
        .accessibilityElement(children: .contain)
    }
}
