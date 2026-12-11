import Foundation
import Testing
@testable import AppDeployX

struct InstallGateTests {
    let device = Device(id: "A", name: "iPhone", osVersion: "18.5")
    let app = URL(fileURLWithPath: "/tmp/Demo.app")

    @Test func installIsAllowedWithDeviceAndApp() {
        #expect(InstallGate.blockReason(device: device, appURL: app, isBusy: false) == nil)
    }

    @Test func explainsWhatIsMissing() {
        #expect(InstallGate.blockReason(device: nil, appURL: app, isBusy: false) == "Select a device first.")
        #expect(InstallGate.blockReason(device: device, appURL: nil, isBusy: false) == "Choose an .app first.")
    }

    @Test func busyWinsOverOtherReasons() {
        #expect(InstallGate.blockReason(device: nil, appURL: nil, isBusy: true) == "An install is in progress.")
    }
}
