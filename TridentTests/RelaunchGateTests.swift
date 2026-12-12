import Foundation
import Sparkle
import Testing
@testable import Trident

/// An update's relaunch waits for a running batch (spec §7).
struct RelaunchGateTests {
    @Test func relaunchesAtOnceWhenNothingIsInstalling() {
        let gate = RelaunchGate()
        #expect(!gate.shouldPostpone(isBusy: false, relaunch: {}))
        #expect(!gate.isWaiting)
    }

    @Test func waitsForTheBatchToEndThenRelaunchesOnce() {
        let gate = RelaunchGate()
        var relaunched = 0
        #expect(gate.shouldPostpone(isBusy: true, relaunch: { relaunched += 1 }))
        #expect(relaunched == 0)
        gate.batchEnded()
        #expect(relaunched == 1)
        gate.batchEnded()                 // a later batch does not relaunch again
        #expect(relaunched == 1)
    }

    /// Sparkle finds optional delegate methods by Objective-C selector. A Swift label that only
    /// "nearly matches" compiles, but Sparkle never calls it, so the gate would be dead.
    @MainActor @Test func sparkleReachesTheGateThroughItsSelector() {
        let delegate = UpdaterDelegate()
        #expect(delegate.responds(to: NSSelectorFromString("updater:shouldPostponeRelaunchForUpdate:untilInvokingBlock:")))

        delegate.isBusy = { true }
        let updater = SPUUpdater(hostBundle: .main, applicationBundle: .main,
                                 userDriver: SPUStandardUserDriver(hostBundle: .main, delegate: nil),
                                 delegate: delegate)       // never started
        var relaunched = 0
        let asSparkleSeesIt: SPUUpdaterDelegate = delegate
        let postponed = asSparkleSeesIt.updater?(updater, shouldPostponeRelaunchForUpdate: .empty(),
                                                 untilInvokingBlock: { relaunched += 1 })
        #expect(postponed == true)
        #expect(relaunched == 0)
        delegate.gate.batchEnded()
        #expect(relaunched == 1)
    }
}
