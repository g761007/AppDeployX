//
//  DevicectlBackend.swift
//  Trident
//

import Foundation

/// Primary backend: Apple's `xcrun devicectl` (ships with Xcode). Lists USB and Wi-Fi devices.
/// Only the `--json-output` file is parsed; Apple says not to parse the terminal text.
nonisolated struct DevicectlBackend: DeviceBackend {
    static let xcrun = URL(fileURLWithPath: "/usr/bin/xcrun")
    static let installCapability = "com.apple.coredevice.feature.installapp"
    static let connectCapability = "com.apple.coredevice.feature.connectdevice"
    /// Seconds allowed to open a Wi-Fi connection before installing (devicectl's minimum is 5).
    static let wifiConnectTimeout = 20
    /// Overall limit for an install over Wi-Fi. USB installs have no limit (Cancel still works).
    static let wifiInstallTimeout = 600

    var kind: BackendKind { .devicectl }

    func isAvailable() async -> Bool {
        guard let result = try? await ProcessRunner.run(executable: Self.xcrun, arguments: ["--find", "devicectl"]) else {
            return false
        }
        return result.succeeded
    }

    func listDevices(log: @escaping LogSink) async throws -> [Device] {
        let (result, json) = try await runWithJSON(["list", "devices", "--timeout", "15"], log: nil)
        guard let json else { throw Self.failure(from: nil, result: result) }
        if let error = Self.errorInfo(in: json) { throw Self.failure(from: error, result: result) }
        return try Self.parseDeviceList(json)
    }

    func install(appURL: URL, on device: Device, log: @escaping LogSink) async throws {
        if device.connection == .wifi && !device.isConnected {
            try await connectOverWiFi(device, log: log)
        }

        var arguments = ["device", "install", "app", "--device", device.id, appURL.path]
        if device.connection == .wifi {
            arguments += ["--timeout", String(Self.wifiInstallTimeout)]
        }
        let (result, json) = try await runWithJSON(arguments, log: log)
        log("devicectl finished, exit code = \(result.status)")
        if let json, Self.outcome(of: json) == "success" { return }
        throw Self.failure(from: json.flatMap(Self.errorInfo), result: result, device: device)
    }

    var supportsLaunch: Bool { true }

    func launch(bundleID: String, on device: Device, log: @escaping LogSink) async throws {
        var arguments = ["device", "process", "launch", "--device", device.id, "--terminate-existing", bundleID]
        if device.connection == .wifi {
            arguments += ["--timeout", "60"]
        }
        let (result, json) = try await runWithJSON(arguments, log: log)
        if let json, Self.outcome(of: json) == "success" { return }
        throw ErrorTranslator.translate(devicectl: json.flatMap(Self.errorInfo), output: json == nil ? result.output : "",
                                        device: device, fallbackTitle: "Launch failed")
    }

    /// Opens the connection to an on-demand Wi-Fi device so an unreachable device fails fast
    /// with a clear message instead of a slow install failure.
    private func connectOverWiFi(_ device: Device, log: @escaping LogSink) async throws {
        log("Connecting to \(device.name) over Wi-Fi…")
        let (result, json) = try await runWithJSON(
            ["device", "info", "details", "--device", device.id, "--timeout", String(Self.wifiConnectTimeout)],
            log: nil
        )
        // For an unreachable device devicectl may still report success with cached data,
        // so also require the install capability, which only a live connection reports.
        if let json, Self.outcome(of: json) == "success", Self.capabilities(inDetails: json).contains(Self.installCapability) {
            log("Connected over Wi-Fi.")
            return
        }
        let info = json.flatMap(Self.errorInfo)
        throw ErrorTranslator.make(.wifiUnreachable, device: device,
                                   raw: info?.summary ?? String(result.output.suffix(2000)))
    }

    // MARK: - Running

    /// Runs devicectl with `--json-output <temp file>` and returns the parsed JSON, if any.
    private func runWithJSON(_ arguments: [String], log: LogSink?) async throws -> (ProcessResult, [String: Any]?) {
        let jsonURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("Trident-devicectl-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: jsonURL) }

        let result = try await ProcessRunner.run(
            executable: Self.xcrun,
            arguments: ["devicectl"] + arguments + ["--json-output", jsonURL.path],
            onOutput: log
        )
        let json = (try? Data(contentsOf: jsonURL))
            .flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
        return (result, json)
    }

    // MARK: - Parsing (pure, unit tested)

    static func outcome(of json: [String: Any]) -> String? {
        (json["info"] as? [String: Any])?["outcome"] as? String
    }

    /// Parses `devicectl list devices` JSON. Keeps physical iOS/iPadOS devices that are
    /// connected (USB or Wi-Fi) or reachable on demand over Wi-Fi; drops simulators and
    /// unavailable devices. Reads only the non-deprecated `properties` object.
    static func parseDeviceList(_ json: [String: Any]) throws -> [Device] {
        guard let result = json["result"] as? [String: Any],
              let entries = result["devices"] as? [[String: Any]] else {
            throw DeployError(kind: .unknown, title: "Unexpected devicectl output",
                              recovery: "See the log for details.", raw: "Missing result.devices")
        }
        return entries.compactMap(device(from:))
    }

    static func device(from entry: [String: Any]) -> Device? {
        let properties = entry["properties"] as? [String: Any] ?? [:]
        let hardware = properties["hardware"] as? [String: Any] ?? [:]
        let connection = properties["connection"] as? [String: Any] ?? [:]
        let state = properties["state"] as? [String: Any] ?? [:]
        let software = properties["software"] as? [String: Any] ?? [:]

        guard hardware["reality"] as? String == "physical",
              hardware["platform"] as? String == "iOS",
              let udid = hardware["udid"] as? String, !udid.isEmpty else { return nil }

        let capabilities = Set((entry["capabilities"] as? [[String: Any]] ?? [])
            .compactMap { $0["featureIdentifier"] as? String })
        let transport = connection["transportType"] as? String
        let connectionState = connection["state"] as? String

        let isConnected: Bool
        switch (connectionState, transport) {
        case ("connected", .some):
            isConnected = true
        case ("disconnected", "localNetwork") where capabilities.contains(connectCapability):
            isConnected = false   // Wi-Fi device devicectl can connect to on demand
        default:
            return nil            // unavailable, or not reachable now
        }

        let osVersion = (software["osVersionNumber"] as? [String: Any])?["stringValue"] as? String ?? "unknown"
        let name = (state["name"] as? String).flatMap { $0.isEmpty ? nil : $0 }
            ?? hardware["marketingName"] as? String ?? "Unknown Device"

        var device = Device(id: udid, name: name, osVersion: osVersion)
        device.connection = transport == "wired" ? .usb : .wifi
        device.backend = .devicectl
        device.isConnected = isConnected
        device.isPaired = (connection["pairingState"] as? String).map { $0 == "paired" } ?? true
        device.developerModeEnabled = developerModeEnabled(state["developerModeStatus"])
        // A connected device must report the install capability; an on-demand Wi-Fi device
        // only reports it after connecting, so it is checked again before installing.
        device.canInstall = isConnected ? capabilities.contains(installCapability) : true
        device.kind = (hardware["deviceType"] as? String).flatMap(DeviceKind.init(rawValue:))
        device.model = (hardware["marketingName"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        return device
    }

    /// `developerModeStatus` is an enum object such as `{"enabled": {"mode": 1}}` (verified);
    /// any other case key is treated as off (GUESSED: the "off" shape was not observed).
    static func developerModeEnabled(_ value: Any?) -> Bool? {
        guard let object = value as? [String: Any], let key = object.keys.first else { return nil }
        return key == "enabled"
    }

    static func capabilities(inDetails json: [String: Any]) -> Set<String> {
        let result = json["result"] as? [String: Any] ?? [:]
        return Set((result["capabilities"] as? [[String: Any]] ?? []).compactMap { $0["featureIdentifier"] as? String })
    }

    // MARK: - Errors

    /// One error in devicectl's chain (outermost first).
    struct ErrorInfo: Equatable, Sendable {
        struct Entry: Equatable, Sendable {
            let domain: String
            let code: Int
            let messages: [String]
        }
        let chain: [Entry]

        var summary: String {
            chain.map { "\($0.domain) \($0.code): \($0.messages.joined(separator: " "))" }
                .joined(separator: "\n")
        }
        var allMessages: [String] { chain.flatMap(\.messages) }
    }

    /// Reads the top-level `error` object, following `NSUnderlyingError`.
    /// userInfo values are wrapped as `{"string": ...}` (verified).
    static func errorInfo(in json: [String: Any]) -> ErrorInfo? {
        guard let error = json["error"] as? [String: Any] else { return nil }
        var chain: [ErrorInfo.Entry] = []
        var current: [String: Any]? = error
        while let e = current, chain.count < 10 {
            let userInfo = e["userInfo"] as? [String: Any] ?? [:]
            let messages = ["NSLocalizedDescription", "NSLocalizedFailureReason", "NSLocalizedRecoverySuggestion"]
                .compactMap { unwrapString(userInfo[$0]) }
            chain.append(.init(domain: e["domain"] as? String ?? "?", code: e["code"] as? Int ?? 0, messages: messages))
            current = unwrapError(userInfo["NSUnderlyingError"])
        }
        return ErrorInfo(chain: chain)
    }

    private static func unwrapString(_ value: Any?) -> String? {
        if let s = value as? String { return s }
        return (value as? [String: Any])?["string"] as? String
    }

    private static func unwrapError(_ value: Any?) -> [String: Any]? {
        guard let object = value as? [String: Any] else { return nil }
        if object["domain"] != nil { return object }
        return object["error"] as? [String: Any]
    }

    static func failure(from info: ErrorInfo?, result: ProcessResult, device: Device? = nil) -> DeployError {
        ErrorTranslator.translate(devicectl: info, output: info == nil ? result.output : "", device: device,
                                  fallbackTitle: "devicectl failed (exit code \(result.status))")
    }
}
