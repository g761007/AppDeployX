//
//  LogLine.swift
//  AppDeployX
//

import Foundation

/// One log line; `deviceID` is set for lines about a single device so the log can be filtered.
nonisolated struct LogLine: Equatable, Sendable {
    var deviceID: String?
    var text: String

    /// Splits tool output into lines and prefixes each with `[device name] `.
    static func lines(_ text: String, deviceID: String?, deviceName: String?) -> [LogLine] {
        let prefix = deviceName.map { "[\($0)] " } ?? ""
        return text.split(separator: "\n", omittingEmptySubsequences: false).map {
            LogLine(deviceID: deviceID, text: prefix + $0)
        }
    }

    /// Appends lines and keeps only the newest `limit`.
    static func appending(_ new: [LogLine], to lines: [LogLine], limit: Int) -> [LogLine] {
        let all = lines + new
        return all.count > limit ? Array(all.suffix(limit)) : all
    }

    /// The log text to show: every line, or only one device's lines.
    static func render(_ lines: [LogLine], deviceID: String?) -> String {
        lines.lazy
            .filter { deviceID == nil || $0.deviceID == deviceID }
            .map(\.text)
            .joined(separator: "\n")
    }
}
