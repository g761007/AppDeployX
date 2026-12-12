import Foundation
import Testing
@testable import Trident

struct LastBatchTests {
    let last = LastBatch(appPath: "/tmp/DD/Build/Products/Debug-iphoneos/Demo.app", deviceIDs: ["A", "B"])

    @Test func roundTripsThroughUserDefaultsData() {
        #expect(LastBatch.decode(last.encoded()) == last)
        #expect(LastBatch.decode(nil) == nil)
        #expect(LastBatch.decode(Data("garbage".utf8)) == nil)
    }
}
