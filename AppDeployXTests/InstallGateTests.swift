import Foundation
import Testing
@testable import AppDeployX

struct DeviceBlockReasonTests {
    @Test func reportsUnpairedDeveloperModeOffAndNoInstallCapability() {
        var d = Device(id: "A", name: "iPhone", osVersion: "18.5", connection: .usb, backend: .devicectl)
        #expect(InstallGate.deviceBlockReason(d) == nil)

        d.isPaired = false
        #expect(InstallGate.deviceBlockReason(d)?.contains("not paired") == true)
        d.isPaired = true

        d.developerModeEnabled = false
        #expect(InstallGate.deviceBlockReason(d)?.contains("Developer Mode is off") == true)
        d.developerModeEnabled = true

        d.canInstall = false
        #expect(InstallGate.deviceBlockReason(d)?.contains("can't accept installs") == true)
    }

    @Test func wifiOnIOSDeployIsBlockedButWiFiOnDevicectlIsAllowed() {
        let viaDevicectl = Device(id: "W", name: "iPhone", osVersion: "26.5", connection: .wifi, backend: .devicectl)
        let viaIOSDeploy = Device(id: "W", name: "iPhone", osVersion: "26.5", connection: .wifi, backend: .iosDeploy)
        #expect(InstallGate.deviceBlockReason(viaDevicectl) == nil)
        #expect(InstallGate.deviceBlockReason(viaIOSDeploy)?.contains("USB only") == true)
    }
}
