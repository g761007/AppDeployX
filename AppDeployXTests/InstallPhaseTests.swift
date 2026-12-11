import Foundation
import Testing
@testable import AppDeployX

struct InstallPhaseTests {
    let t0 = Date(timeIntervalSince1970: 1_000)
    let t1 = Date(timeIntervalSince1970: 2_000)
    let error = DeployError(kind: .unknown, title: "Install failed", recovery: "See the log.", raw: "boom")

    func reduce(_ phase: InstallPhase, _ event: InstallEvent, didCancel: Bool = false, now: Date? = nil) -> InstallPhase {
        InstallPhase.reduce(phase, event, didCancel: didCancel, now: now ?? t1)
    }

    @Test func successfulInstallEndsInSucceededWithDeviceName() {
        let installing = reduce(.idle, .started(device: "iPhone"), now: t0)
        #expect(installing == .installing(device: "iPhone", startedAt: t0))
        #expect(reduce(installing, .installSucceeded) == .succeeded(device: "iPhone", at: t1, launch: .notRequested))
    }

    @Test func failedInstallKeepsTheError() {
        let installing = InstallPhase.installing(device: "iPhone", startedAt: t0)
        #expect(reduce(installing, .installFailed(error)) == .failed(error, at: t1))
    }

    @Test func cancelGoesThroughCancellingThenCancelledNotFailed() {
        let installing = InstallPhase.installing(device: "iPhone", startedAt: t0)
        let cancelling = reduce(installing, .cancelRequested, didCancel: true)
        #expect(cancelling == .cancelling)
        #expect(cancelling.isBusy)
        // SIGTERM makes the tool exit with an error; that must not be shown as a failure.
        #expect(reduce(cancelling, .installFailed(error), didCancel: true) == .cancelled(at: t1))
    }

    @Test func cancelRacingWithASuccessfulExitStillCountsAsCancelled() {
        let installing = InstallPhase.installing(device: "iPhone", startedAt: t0)
        #expect(reduce(installing, .installSucceeded, didCancel: true) == .cancelled(at: t1))
    }

    @Test func startIsIgnoredWhileBusy() {
        let installing = InstallPhase.installing(device: "A", startedAt: t0)
        #expect(reduce(installing, .started(device: "B")) == installing)
        #expect(reduce(.cancelling, .started(device: "B")) == .cancelling)
    }

    @Test func newInstallClearsThePreviousResult() {
        for previous in [InstallPhase.succeeded(device: "A", at: t0, launch: .notRequested), .failed(error, at: t0), .cancelled(at: t0)] {
            #expect(reduce(previous, .started(device: "B"), now: t1) == .installing(device: "B", startedAt: t1))
        }
    }

    @Test func lateEventsAfterTheInstallEndedAreIgnored() {
        let done = InstallPhase.succeeded(device: "A", at: t0, launch: .notRequested)
        #expect(reduce(done, .installFailed(error)) == done)
        #expect(reduce(done, .cancelRequested) == done)
        #expect(reduce(.idle, .installSucceeded) == .idle)
    }

    @Test func launchAfterASuccessfulInstall() {
        let installed = InstallPhase.succeeded(device: "iPhone", at: t0, launch: .notRequested)
        let launching = reduce(installed, .launchStarted)
        #expect(launching == .launching(device: "iPhone"))
        #expect(launching.isBusy)
        #expect(reduce(launching, .launchSucceeded) == .succeeded(device: "iPhone", at: t1, launch: .launched))
    }

    @Test func launchFailureKeepsTheInstallSuccessful() {
        let launching = InstallPhase.launching(device: "iPhone")
        #expect(reduce(launching, .launchFailed(error)) == .succeeded(device: "iPhone", at: t1, launch: .failed(error)))
    }

    @Test func launchEventsOutsideTheirStateAreIgnored() {
        #expect(reduce(.idle, .launchStarted) == .idle)
        #expect(reduce(.failed(error, at: t0), .launchStarted) == .failed(error, at: t0))
        let launching = InstallPhase.launching(device: "iPhone")
        #expect(reduce(launching, .cancelRequested, didCancel: true) == launching)
        #expect(reduce(launching, .installFailed(error)) == launching)
        #expect(reduce(.idle, .launchSucceeded) == .idle)
    }

    @Test func onlyInstallingAndCancellingAreBusy() {
        #expect(!InstallPhase.idle.isBusy)
        #expect(InstallPhase.installing(device: "A", startedAt: t0).isBusy)
        #expect(InstallPhase.cancelling.isBusy)
        #expect(!InstallPhase.succeeded(device: "A", at: t0, launch: .notRequested).isBusy)
        #expect(!InstallPhase.failed(error, at: t0).isBusy)
        #expect(!InstallPhase.cancelled(at: t0).isBusy)
    }
}
