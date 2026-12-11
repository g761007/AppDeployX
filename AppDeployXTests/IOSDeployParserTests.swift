import Testing
@testable import AppDeployX

struct IOSDeployParserTests {
    @Test func parsesOnlyUSBDevicesFromConcatenatedJSON() throws {
        let devices = IOSDeployBackend.parseDetectOutput(try Fixture.text("ios-deploy-detect.txt"))

        // The WIFI device is dropped (ios-deploy installs with --no-wifi) and the duplicate is ignored.
        #expect(devices.map(\.id) == ["00008101-000000000000001E", "00008120-000000000000003E"])
        #expect(devices.allSatisfy { $0.connection == .usb && $0.backend == .iosDeploy })
    }

    @Test func keepsBracesAndQuotesInsideDeviceNames() throws {
        let devices = IOSDeployBackend.parseDetectOutput(try Fixture.text("ios-deploy-detect.txt"))
        #expect(devices.first?.name == "Test {iPhone} \"mini\"")
        #expect(devices.first?.osVersion == "18.5")
    }

    @Test func fallsBackToModelNameWhenDeviceNameIsEmpty() throws {
        let devices = IOSDeployBackend.parseDetectOutput(try Fixture.text("ios-deploy-detect.txt"))
        #expect(devices.last?.name == "iPhone X")
    }

    @Test func emptyOrBrokenOutputYieldsNoDevices() {
        #expect(IOSDeployBackend.parseDetectOutput("").isEmpty)
        #expect(IOSDeployBackend.parseDetectOutput("[....] Timed out waiting for device").isEmpty)
        #expect(IOSDeployBackend.parseDetectOutput("{\"Event\": \"DeviceDetected\", \"Interface\": ").isEmpty)
    }
}
