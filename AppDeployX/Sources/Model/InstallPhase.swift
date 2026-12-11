//
//  InstallPhase.swift
//  AppDeployX
//

import Foundation

nonisolated enum InstallEvent: Equatable, Sendable {
    case started(device: String)
    case cancelRequested
    case installSucceeded
    case installFailed(DeployError)
    case launchStarted
    case launchSucceeded
    case launchFailed(DeployError)
}

/// What happened to "launch after install" once the install succeeded.
nonisolated enum LaunchOutcome: Equatable, Sendable {
    case notRequested
    case launched
    case failed(DeployError)
}

/// The install state machine. `reduce` is pure so every transition is unit tested.
nonisolated enum InstallPhase: Equatable, Sendable {
    case idle
    case installing(device: String, startedAt: Date)
    case cancelling
    case launching(device: String)
    case succeeded(device: String, at: Date, launch: LaunchOutcome)
    case failed(DeployError, at: Date)
    case cancelled(at: Date)

    var isBusy: Bool {
        switch self {
        case .installing, .cancelling, .launching: return true
        default: return false
        }
    }

    /// - Parameter didCancel: true once the user pressed Cancel for the running install.
    ///   When the tool exits after that, the result is always `.cancelled`, whatever its exit code.
    static func reduce(_ phase: InstallPhase, _ event: InstallEvent, didCancel: Bool, now: Date) -> InstallPhase {
        switch event {
        case .started(let device):
            // A new install clears the previous result; ignored while busy.
            return phase.isBusy ? phase : .installing(device: device, startedAt: now)

        case .cancelRequested:
            if case .installing = phase { return .cancelling }
            return phase

        case .installSucceeded, .installFailed:
            if case .launching = phase { return phase }
            guard phase.isBusy else { return phase }
            if didCancel || phase == .cancelling { return .cancelled(at: now) }
            guard case .installing(let device, _) = phase else { return phase }
            if case .installFailed(let error) = event { return .failed(error, at: now) }
            return .succeeded(device: device, at: now, launch: .notRequested)

        case .launchStarted:
            if case .succeeded(let device, _, .notRequested) = phase { return .launching(device: device) }
            return phase

        case .launchSucceeded, .launchFailed:
            // A launch failure never turns a successful install into a failure.
            guard case .launching(let device) = phase else { return phase }
            if case .launchFailed(let error) = event { return .succeeded(device: device, at: now, launch: .failed(error)) }
            return .succeeded(device: device, at: now, launch: .launched)
        }
    }
}
