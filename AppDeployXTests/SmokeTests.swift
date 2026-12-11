import Testing
@testable import AppDeployX

struct SmokeTests {
    @Test func deviceKeepsUDIDAsIdentifier() {
        let device = Device(id: "UDID-1", name: "iPhone", osVersion: "18.5")
        #expect(device.id == "UDID-1")
    }
}
