//
//  ProcessRunner.swift
//  AppDeployX
//

import Foundation

nonisolated struct ProcessResult: Sendable {
    let status: Int32
    let reason: Process.TerminationReason
    /// Combined stdout and stderr.
    let output: String

    var succeeded: Bool { reason == .exit && status == 0 }
}

/// Runs an external tool off the main thread, streams its output and
/// terminates it when the calling Task is cancelled.
nonisolated enum ProcessRunner {
    static func run(
        executable: URL,
        arguments: [String],
        onOutput: (@Sendable (String) -> Void)? = nil
    ) async throws -> ProcessResult {
        let process = Process()
        let pipe = Pipe()
        process.executableURL = executable
        process.arguments = arguments
        process.standardOutput = pipe
        process.standardError = pipe

        let buffer = OutputBuffer()
        let handle = pipe.fileHandleForReading

        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<ProcessResult, Error>) in
                handle.readabilityHandler = { h in
                    let data = h.availableData
                    guard !data.isEmpty else { return }
                    if let text = buffer.append(data) { onOutput?(text) }
                }
                process.terminationHandler = { proc in
                    handle.readabilityHandler = nil
                    let rest = handle.readDataToEndOfFile()
                    if let text = buffer.append(rest) { onOutput?(text) }
                    continuation.resume(returning: ProcessResult(
                        status: proc.terminationStatus,
                        reason: proc.terminationReason,
                        output: buffer.text
                    ))
                }
                do {
                    try process.run()
                    if Task.isCancelled { process.terminate() }
                } catch {
                    handle.readabilityHandler = nil
                    process.terminationHandler = nil
                    continuation.resume(throwing: error)
                }
            }
        } onCancel: {
            if process.isRunning { process.terminate() }
        }
    }
}

/// Thread-safe accumulator for process output.
private nonisolated final class OutputBuffer: @unchecked Sendable {
    private let lock = NSLock()
    private var data = Data()

    /// Appends data and returns it as text, or nil when empty.
    func append(_ chunk: Data) -> String? {
        guard !chunk.isEmpty else { return nil }
        lock.lock(); data.append(chunk); lock.unlock()
        let text = String(decoding: chunk, as: UTF8.self).trimmingCharacters(in: .newlines)
        return text.isEmpty ? nil : text
    }

    var text: String {
        lock.lock(); defer { lock.unlock() }
        return String(decoding: data, as: UTF8.self)
    }
}
