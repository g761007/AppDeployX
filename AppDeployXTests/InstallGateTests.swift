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

struct SelectionTests {
    let a = Device(id: "A", name: "iPhone A", osVersion: "18.5")
    let b = Device(id: "B", name: "iPhone B", osVersion: "26.5")

    @Test func keepsThePreviousSelectionWhenStillConnected() {
        #expect(InstallGate.nextSelection(previousID: "B", devices: [a, b]) == "B")
    }

    @Test func picksTheFirstDeviceWhenThePreviousOneIsGone() {
        #expect(InstallGate.nextSelection(previousID: "gone", devices: [a, b]) == "A")
        #expect(InstallGate.nextSelection(previousID: nil, devices: [b, a]) == "B")
    }

    @Test func noDevicesMeansNoSelection() {
        #expect(InstallGate.nextSelection(previousID: "A", devices: []) == nil)
    }
}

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
        #expect(InstallGate.blockReason(device: viaIOSDeploy, appURL: URL(fileURLWithPath: "/tmp/A.app"), isBusy: false)?.contains("USB only") == true)
    }
}
