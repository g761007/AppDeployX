//
//  BatchResultView.swift
//  AppDeployX
//

import SwiftUI

/// The current or last batch: a summary line, each distinct error once, and one row per device.
struct BatchResultView: View {
    @EnvironmentObject var state: AppState
    let batch: BatchRun

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            mergedErrors
            VStack(alignment: .leading, spacing: 8) {
                ForEach(batch.jobs) { job in
                    row(job)
                    if job.id != batch.jobs.last?.id { Divider() }
                }
            }
        }
    }

    private var header: some View {
        HStack {
            TimelineView(.periodic(from: batch.startedAt, by: 1)) { context in
                Text(batch.headline(now: context.date))
                    .font(.headline)
                    .monospacedDigit()
            }
            Spacer()
            if !batch.isBusy {
                if !batch.failedIDs.isEmpty {
                    Button("Retry Failed") { state.retryFailed() }
                }
                if !batch.launchableIDs.isEmpty {
                    Button("Launch All") { state.launchAll() }
                        .help("Launch the app on every device it was installed on (devicectl devices only).")
                }
            }
            Button {
                state.copySummary()
            } label: {
                Label("Copy Summary", systemImage: "doc.on.doc")
            }
            .help("Copy the result of each device as text (device names only, no identifiers).")
        }
    }

    /// The same failure on several devices is explained once, with its next step.
    @ViewBuilder
    private var mergedErrors: some View {
        let errors = batch.summary.mergedErrors
        if !errors.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(errors.indices, id: \.self) { i in
                    let merged = errors[i]
                    VStack(alignment: .leading, spacing: 2) {
                        Label("\(merged.error.title): \(merged.deviceNames.joined(separator: ", "))",
                              systemImage: "xmark.octagon.fill")
                            .foregroundStyle(.red)
                        Text(merged.error.recovery)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    }
                }
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 6).fill(Color.red.opacity(0.08)))
        }
    }

    private func row(_ job: DeviceJob) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text(job.device.name).bold()
                Text("iOS \(job.device.osVersion) · \(job.device.connection.displayName)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(width: 160, alignment: .leading)
            JobStatusView(job: job)
            Spacer()
            actions(job)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func actions(_ job: DeviceJob) -> some View {
        switch job.state {
        case .queued, .active(.installing):
            Button("Cancel") { state.cancelInstall(deviceID: job.id) }
        case .skipped(_, true) where !batch.isBusy:
            Button("Install Anyway") { state.installAnyway(job.id) }
                .help("Install even though the check above failed.")
        case .active(.failed), .active(.cancelled):
            if !batch.isBusy {
                Button("Retry") { state.retry([job.id]) }
            }
        default:
            EmptyView()
        }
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
        case .active(.failed(let error, _)):
            // The next step is shown once for all devices in the error box above.
            Label(error.title, systemImage: "xmark.octagon.fill")
                .foregroundStyle(.red)
        case .active(let phase):
            InstallStatusView(phase: phase, isWiFi: job.device.connection == .wifi)
        }
    }
}
