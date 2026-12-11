//
//  IOSDeployBackend.swift
//  AppDeployX
//

import Foundation

/// Fallback backend wrapping the `ios-deploy` CLI. USB only.
nonisolated struct IOSDeployBackend: DeviceBackend {
    static let searchPaths = [
        "/opt/homebrew/bin/ios-deploy",   // Apple Silicon
        "/usr/local/bin/ios-deploy"       // Intel
    ]

    var kind: BackendKind { .iosDeploy }

    var executableURL: URL? {
        Self.searchPaths
            .first { FileManager.default.isExecutableFile(atPath: $0) }
            .map { URL(fileURLWithPath: $0) }
    }

    func isAvailable() -> Bool { executableURL != nil }

    func listDevices(log: @escaping LogSink) async throws -> [Device] {
        let result = try await run(["-c", "-j", "-t", "3"], log: nil)
        return Self.parseDetectOutput(result.output)
    }

    func install(appURL: URL, on device: Device, log: @escaping LogSink) async throws {
        let result = try await run(["--id", device.id, "--bundle", appURL.path, "--no-wifi"], log: log)
        log("ios-deploy finished, exit code = \(result.status)")
        guard result.succeeded else {
            throw ErrorTranslator.translate(iosDeployOutput: result.output, exitStatus: result.status, device: device)
        }
    }

    /// Launching with ios-deploy needs the DeveloperDiskImage and lldb, which no longer work on iOS 17+.
    var supportsLaunch: Bool { false }

    func launch(bundleID: String, on device: Device, log: @escaping LogSink) async throws {
        throw DeployError(kind: .unknown, title: "Launch after install needs devicectl",
                          recovery: "Launch the app on the device by hand.", raw: "")
    }

    private func run(_ arguments: [String], log: LogSink?) async throws -> ProcessResult {
        guard let url = executableURL else {
            throw DeployError(
                kind: .toolMissing,
                title: "ios-deploy not found",
                recovery: "Install it with: brew install ios-deploy (only needed for devices devicectl can't install on).",
                raw: "Searched: \(Self.searchPaths.joined(separator: ", "))"
            )
        }
        return try await ProcessRunner.run(executable: url, arguments: arguments, onOutput: log)
    }

    // MARK: - Parsing

    /// Parses `ios-deploy -c -j` output: concatenated JSON objects such as
    /// `{"Event":"DeviceDetected","Interface":"USB","Device":{...}}`.
    /// Only USB devices are returned; duplicates are dropped.
    static func parseDetectOutput(_ output: String) -> [Device] {
        var devices: [Device] = []
        for chunk in splitJSONObjects(output) {
            guard let data = chunk.data(using: .utf8),
                  let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  object["Event"] as? String == "DeviceDetected",
                  object["Interface"] as? String == "USB",
                  let info = object["Device"] as? [String: Any],
                  let udid = info["DeviceIdentifier"] as? String,
                  !udid.isEmpty,
                  !devices.contains(where: { $0.id == udid })
            else { continue }

            let name = (info["DeviceName"] as? String).flatMap { $0.isEmpty ? nil : $0 }
                ?? (info["modelName"] as? String) ?? "Unknown Device"
            let os = info["ProductVersion"] as? String ?? "unknown"
            devices.append(Device(id: udid, name: name, osVersion: os, connection: .usb, backend: .iosDeploy))
        }
        return devices
    }

    /// Splits text into top-level `{...}` JSON object strings, ignoring braces inside strings
    /// and any non-JSON text between objects.
    static func splitJSONObjects(_ text: String) -> [String] {
        var objects: [String] = []
        var current = ""
        var depth = 0
        var inString = false
        var escaped = false

        for char in text {
            if depth == 0 {
                guard char == "{" else { continue }
                current = "{"
                depth = 1
                continue
            }
            current.append(char)
            if inString {
                if escaped { escaped = false }
                else if char == "\\" { escaped = true }
                else if char == "\"" { inString = false }
                continue
            }
            switch char {
            case "\"": inString = true
            case "{": depth += 1
            case "}":
                depth -= 1
                if depth == 0 { objects.append(current) }
            default: break
            }
        }
        return objects
    }
}
