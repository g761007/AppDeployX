import Testing
@testable import AppDeployX

struct BackendSelectorTests {
    func device(_ id: String, os: String = "18.5", connection: ConnectionType = .usb,
                backend: BackendKind, canInstall: Bool = true) -> Device {
        var d = Device(id: id, name: id, osVersion: os, connection: connection, backend: backend)
        d.canInstall = canInstall
        return d
    }

    @Test func devicectlWinsWhenItCanInstall() {
        let merged = BackendSelector.merge(
            devicectl: [device("A", backend: .devicectl)],
            iosDeploy: [device("A", backend: .iosDeploy)],
            force: nil)
        #expect(merged.map(\.backend) == [.devicectl])
    }

    @Test func olderIOSOrMissingCapabilityFallsBackToIOSDeployWhenItSeesTheDevice() {
        let merged = BackendSelector.merge(
            devicectl: [device("Old", os: "16.7", backend: .devicectl),
                        device("NoCap", backend: .devicectl, canInstall: false)],
            iosDeploy: [device("Old", os: "16.7", backend: .iosDeploy),
                        device("NoCap", backend: .iosDeploy)],
            force: nil)
        #expect(merged.map(\.backend) == [.iosDeploy, .iosDeploy])
    }

    @Test func devicesOnlySeenByIOSDeployAreAdded() {
        let merged = BackendSelector.merge(
            devicectl: [device("A", backend: .devicectl)],
            iosDeploy: [device("B", os: "15.8", backend: .iosDeploy)],
            force: nil)
        #expect(merged.map(\.id) == ["A", "B"])
        #expect(merged.map(\.backend) == [.devicectl, .iosDeploy])
    }

    @Test func wifiDevicesStayOnDevicectl() {
        let merged = BackendSelector.merge(
            devicectl: [device("W", connection: .wifi, backend: .devicectl)],
            iosDeploy: [],
            force: nil)
        #expect(merged.first?.backend == .devicectl)
        #expect(merged.first?.connection == .wifi)
    }

    @Test func withoutDevicectlEverythingUsesIOSDeploy() {
        let merged = BackendSelector.merge(devicectl: nil, iosDeploy: [device("A", backend: .iosDeploy)], force: nil)
        #expect(merged.map(\.backend) == [.iosDeploy])
    }

    @Test func withNoToolsTheListIsEmpty() {
        #expect(BackendSelector.merge(devicectl: nil, iosDeploy: nil, force: nil).isEmpty)
    }

    @Test func forcingIOSDeployMarksWiFiDevicesAsBlocked() {
        let merged = BackendSelector.merge(
            devicectl: [device("A", backend: .devicectl), device("W", connection: .wifi, backend: .devicectl)],
            iosDeploy: [device("A", backend: .iosDeploy)],
            force: .iosDeploy)
        #expect(merged.map(\.id) == ["A", "W"])
        #expect(merged.allSatisfy { $0.backend == .iosDeploy })
        let wifi = merged[1]
        #expect(InstallGate.deviceBlockReason(wifi)?.contains("USB only") == true)
        #expect(InstallGate.deviceBlockReason(merged[0]) == nil)
    }

    @Test func forcingDevicectlIgnoresIOSDeploy() {
        let merged = BackendSelector.merge(
            devicectl: [device("A", os: "16.7", backend: .devicectl)],
            iosDeploy: [device("A", os: "16.7", backend: .iosDeploy), device("B", backend: .iosDeploy)],
            force: .devicectl)
        #expect(merged.map(\.id) == ["A"])
        #expect(merged.map(\.backend) == [.devicectl])
    }

    @Test func forceBackendDefaultParsing() {
        #expect(BackendSelector.forcedBackend("ios-deploy") == .iosDeploy)
        #expect(BackendSelector.forcedBackend(" DeviceCtl ") == .devicectl)
        #expect(BackendSelector.forcedBackend("bogus") == nil)
        #expect(BackendSelector.forcedBackend(nil) == nil)
    }
}

struct DisplayOrderTests {
    @Test func usbFirstThenConnectedWiFiThenOnDemandWiFiKeepingOriginalOrder() {
        var onDemand = Device(id: "W2", name: "W2", osVersion: "26.5", connection: .wifi, backend: .devicectl)
        onDemand.isConnected = false
        let connectedWiFi = Device(id: "W1", name: "W1", osVersion: "26.5", connection: .wifi, backend: .devicectl)
        let usbA = Device(id: "U1", name: "U1", osVersion: "18.5", connection: .usb, backend: .devicectl)
        let usbB = Device(id: "U2", name: "U2", osVersion: "18.5", connection: .usb, backend: .devicectl)

        let merged = BackendSelector.merge(devicectl: [onDemand, usbA, connectedWiFi, usbB], iosDeploy: nil, force: nil)
        #expect(merged.map(\.id) == ["U1", "U2", "W1", "W2"])
        // So a fresh refresh selects the USB device by default.
        #expect(InstallGate.nextSelection(previousID: nil, devices: merged) == "U1")
    }
}
