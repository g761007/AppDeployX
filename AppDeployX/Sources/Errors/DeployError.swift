//
//  DeployError.swift
//  AppDeployX
//

import Foundation

/// A failure shown to the user: a short title, what to do next, and the raw tool output.
nonisolated struct DeployError: Error, Equatable, Sendable {
    enum Kind: Sendable, Equatable {
        case toolMissing
        case wifiUnreachable
        case unknown
    }

    let kind: Kind
    let title: String
    let recovery: String
    /// Raw tool output or error chain, always written to the log.
    let raw: String
}
