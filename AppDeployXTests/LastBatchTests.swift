import Foundation
import Testing
@testable import AppDeployX

struct LastBatchTests {
    let last = LastBatch(appPath: "/tmp/DD/Build/Products/Debug-iphoneos/Demo.app", deviceIDs: ["A", "B"])

    @Test func roundTripsThroughUserDefaultsData() {
        #expect(LastBatch.decode(last.encoded()) == last)
        #expect(LastBatch.decode(nil) == nil)
        #expect(LastBatch.decode(Data("garbage".utf8)) == nil)
    }

    @Test func installAgainNeedsTheAppAndAtLeastOneConnectedDevice() {
        #expect(last.unavailableReason(appExists: true, listedDeviceIDs: ["B", "C"], isBusy: false) == nil)
        #expect(last.unavailableReason(appExists: false, listedDeviceIDs: ["A"], isBusy: false)?.contains("no longer at") == true)
        #expect(last.unavailableReason(appExists: true, listedDeviceIDs: ["C"], isBusy: false) == "None of the last batch's devices is connected.")
        #expect(last.unavailableReason(appExists: false, listedDeviceIDs: [], isBusy: true) == "An install is in progress.")
    }
}
