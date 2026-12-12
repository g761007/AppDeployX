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
}
