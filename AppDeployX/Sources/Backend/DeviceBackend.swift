//
//  DeviceBackend.swift
//  AppDeployX
//

import Foundation

typealias LogSink = @Sendable (String) -> Void

/// A tool that can list devices and install an .app on one.
/// Cancellation is done by cancelling the calling Task.
nonisolated protocol DeviceBackend: Sendable {
    var kind: BackendKind { get }
    func isAvailable() async -> Bool
    func listDevices(log: @escaping LogSink) async throws -> [Device]
    func install(appURL: URL, on device: Device, log: @escaping LogSink) async throws
    var supportsLaunch: Bool { get }
    func launch(bundleID: String, on device: Device, log: @escaping LogSink) async throws
}
