//
//  LogDrawer.swift
//  Trident
//

import SwiftUI

/// The log, as a bottom drawer between the device table and the target bar (⌥⌘L).
/// Its height is dragged with the handle on top (96–260 pt); the target bar never moves.
struct LogDrawer: View {
    @EnvironmentObject var state: AppState
    @State private var dragStart: CGFloat?
    private let logBottomID = "LOG_BOTTOM"

    /// Devices that have log lines, in batch order, for the filter menu.
    private var filterDevices: [Device] {
        state.batch?.jobs.map(\.device) ?? state.devices
    }

    var body: some View {
        VStack(spacing: 0) {
            handle
            HStack {
                Text("Log").font(.headline)
                Spacer()
                Picker("Show", selection: $state.logFilterDeviceID) {
                    Text("All devices").tag(String?.none)
                    ForEach(filterDevices) { device in
                        Text(device.name).tag(String?.some(device.id))
                    }
                }
                .labelsHidden()
                .fixedSize()
                Button("Copy") { state.copyLog() }
                    .disabled(state.logLines.isEmpty)
                Button("Clear") { state.clearLog() }
            }
            .controlSize(.small)
            .padding(.horizontal, 10)
            .padding(.bottom, 4)
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(state.logLines.isEmpty ? String(localized: "No logs yet") : state.visibleLogText)
                            .font(.system(.footnote, design: .monospaced))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Color.clear.frame(height: 0).id(logBottomID)
                    }
                    .padding(.horizontal, 10)
                }
                .onChange(of: state.logLines) {
                    guard !state.logLines.isEmpty else { return }
                    DispatchQueue.main.async {
                        withAnimation(nil) { proxy.scrollTo(logBottomID, anchor: .bottom) }
                    }
                }
                .onAppear { proxy.scrollTo(logBottomID, anchor: .bottom) }
            }
        }
        .frame(height: state.logHeight)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.secondary.opacity(0.07)))
    }

    private var handle: some View {
        Capsule()
            .fill(Color.secondary.opacity(0.4))
            .frame(width: 36, height: 4)
            .frame(maxWidth: .infinity, minHeight: 10)
            .contentShape(Rectangle())
            .onHover { inside in if inside { NSCursor.resizeUpDown.push() } else { NSCursor.pop() } }
            .gesture(DragGesture(minimumDistance: 1)
                .onChanged { value in
                    let start = dragStart ?? state.logHeight
                    dragStart = start
                    state.logHeight = min(260, max(96, start - value.translation.height))
                }
                .onEnded { _ in dragStart = nil })
            .accessibilityLabel(Text("Log height"))
    }
}
