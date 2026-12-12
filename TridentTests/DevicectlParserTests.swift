import Foundation
import Testing
@testable import Trident

struct DevicectlParserTests {
    func listFixture() throws -> [String: Any] {
        try #require(try JSONSerialization.jsonObject(with: Fixture.data("devicectl-list-devices.json")) as? [String: Any])
    }

    @Test func keepsUSBAndReachableWiFiDevicesAndDropsSimulatorsAndUnavailable() throws {
        let devices = try DevicectlBackend.parseDeviceList(try listFixture())
        // Fixture (from a real list, de-identified): 1 unavailable, 1 Wi-Fi connected,
        // 1 Wi-Fi on demand, 2 simulators, 1 USB connected.
        #expect(devices.map(\.id) == ["00000002-0000000000000002", "00000003-0000000000000003", "00000006-0000000000000006"])
        #expect(devices.allSatisfy { $0.backend == .devicectl })
    }

    /// The row shows the model ("iPhone 12 mini"), read from the non-deprecated `hardware.marketingName`.
    @Test func readsTheModelName() throws {
        let byID = Dictionary(uniqueKeysWithValues: try DevicectlBackend.parseDeviceList(try listFixture()).map { ($0.id, $0) })
        #expect(byID["00000006-0000000000000006"]?.model == "iPhone 12 mini")
    }

    @Test func mapsTransportToConnectionTypeAndState() throws {
        let byID = Dictionary(uniqueKeysWithValues: try DevicectlBackend.parseDeviceList(try listFixture()).map { ($0.id, $0) })

        let usb = try #require(byID["00000006-0000000000000006"])
        #expect(usb.connection == .usb && usb.isConnected && usb.canInstall)
        #expect(usb.osVersion == "18.5")
        #expect(usb.developerModeEnabled == true)
        #expect(usb.kind == .iPhone)

        let wifiConnected = try #require(byID["00000002-0000000000000002"])
        #expect(wifiConnected.connection == .wifi && wifiConnected.isConnected && wifiConnected.canInstall)

        // On-demand Wi-Fi: no install capability until connected, but still installable.
        let wifiOnDemand = try #require(byID["00000003-0000000000000003"])
        #expect(wifiOnDemand.connection == .wifi && !wifiOnDemand.isConnected && wifiOnDemand.canInstall)
    }

    @Test func connectedDeviceWithoutInstallCapabilityCannotInstall() {
        let entry: [String: Any] = [
            "capabilities": [["featureIdentifier": "com.apple.coredevice.feature.tags"]],
            "properties": [
                "hardware": ["reality": "physical", "platform": "iOS", "udid": "X"],
                "connection": ["state": "connected", "transportType": "wired", "pairingState": "paired"],
                "state": ["name": "Old iPhone"],
                "software": ["osVersionNumber": ["stringValue": "16.7"]],
            ],
        ]
        let device = DevicectlBackend.device(from: entry)
        #expect(device?.canInstall == false)
        #expect(device?.developerModeEnabled == nil)
        #expect(device?.kind == nil)   // no deviceType reported
    }

    @Test func missingFieldsDoNotCrash() throws {
        #expect(DevicectlBackend.device(from: [:]) == nil)
        #expect(throws: DeployError.self) { try DevicectlBackend.parseDeviceList(["info": ["outcome": "success"]]) }
    }

    @Test func developerModeStatusShapes() {
        #expect(DevicectlBackend.developerModeEnabled(["enabled": ["mode": 1]]) == true)   // verified shape
        #expect(DevicectlBackend.developerModeEnabled(["disabled": [:]]) == false)       // GUESSED shape
        #expect(DevicectlBackend.developerModeEnabled(nil) == nil)
        #expect(DevicectlBackend.developerModeEnabled(NSNull()) == nil)
    }

    @Test func readsTheWrappedErrorFromAFailedCommand() throws {
        let json = try #require(try JSONSerialization.jsonObject(with: Fixture.data("devicectl-error-device-not-found.json")) as? [String: Any])
        #expect(DevicectlBackend.outcome(of: json) == "failed")
        let info = try #require(DevicectlBackend.errorInfo(in: json))
        #expect(info.chain.count == 1)
        #expect(info.chain[0].domain == "com.apple.dt.CoreDeviceError")
        #expect(info.chain[0].code == 1000)
        #expect(info.chain[0].messages == ["The specified device was not found. (Name: NOT-A-DEVICE)"])
    }

    @Test func followsNestedUnderlyingErrors() throws {
        let json: [String: Any] = ["error": [
            "domain": "com.apple.dt.CoreDeviceError", "code": 3002,
            "userInfo": [
                "NSLocalizedDescription": ["string": "Failed to install the app on the device."],
                "NSUnderlyingError": ["error": [
                    "domain": "com.apple.dt.MobileInstallation", "code": -402620383,
                    "userInfo": ["NSLocalizedDescription": ["string": "No space is available on the device."]],
                ]],
            ],
        ]]
        let info = try #require(DevicectlBackend.errorInfo(in: json))
        #expect(info.chain.map(\.domain) == ["com.apple.dt.CoreDeviceError", "com.apple.dt.MobileInstallation"])
        #expect(info.allMessages.last == "No space is available on the device.")
    }

    @Test func detailsCapabilitiesComeFromResult() {
        let json: [String: Any] = ["result": ["capabilities": [["featureIdentifier": DevicectlBackend.installCapability]]]]
        #expect(DevicectlBackend.capabilities(inDetails: json) == [DevicectlBackend.installCapability])
        #expect(DevicectlBackend.capabilities(inDetails: [:]).isEmpty)
    }

    @Test(arguments: ["devicectl-install-success.json", "devicectl-launch-success.json"])
    func realSuccessOutputsAreSuccessWithoutError(fixture: String) throws {
        // Captured from a real USB install and launch (iOS 18.5) on 2026-12-11, de-identified.
        let json = try #require(try JSONSerialization.jsonObject(with: Fixture.data(fixture)) as? [String: Any])
        #expect(DevicectlBackend.outcome(of: json) == "success")
        #expect(DevicectlBackend.errorInfo(in: json) == nil)
    }

    @Test func readsIPadDeviceType() {
        let entry: [String: Any] = [
            "capabilities": [["featureIdentifier": DevicectlBackend.installCapability]],
            "properties": [
                "hardware": ["reality": "physical", "platform": "iOS", "udid": "P", "deviceType": "iPad"],
                "connection": ["state": "connected", "transportType": "wired"],
            ],
        ]
        #expect(DevicectlBackend.device(from: entry)?.kind == .iPad)
        #expect(DeviceKind.iPad.familyNumber == 2 && DeviceKind.iPhone.familyNumber == 1)
    }
}
