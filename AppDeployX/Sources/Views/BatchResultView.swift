//
//  BatchResultView.swift
//  AppDeployX
//

import SwiftUI

/// One row per device of the current or last batch.
struct BatchResultView: View {
    @EnvironmentObject var state: AppState
    let batch: BatchRun

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(batch.jobs) { job in
                HStack(alignment: .top) {
                    Text(job.device.name).bold()
                        .frame(minWidth: 120, alignment: .leading)
                    JobStatusView(job: job)
                    Spacer()
                    if job.isBusy, job.phase != .cancelling, !isLaunching(job) {
                        Button("Cancel") { state.cancelInstall(deviceID: job.id) }
                    }
                }
            }
        }
    }

    private func isLaunching(_ job: DeviceJob) -> Bool {
        if case .launching = job.phase { return true }
        return false
    }
}

struct JobStatusView: View {
    let job: DeviceJob

    var body: some View {
        switch job.state {
        case .queued:
            Label("Waiting…", systemImage: "clock")
                .foregroundStyle(.secondary)
        case .skipped(let reason, _):
            VStack(alignment: .leading, spacing: 2) {
                Label("Skipped", systemImage: "forward.circle")
                    .foregroundStyle(.secondary)
                Text(reason)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        case .active(let phase):
            InstallStatusView(phase: phase, isWiFi: job.device.connection == .wifi)
        }
    }
}
