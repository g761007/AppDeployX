import Foundation
import Testing
@testable import AppDeployX

struct ErrorTranslatorTests {
    let usb = Device(id: "A", name: "Test iPhone", osVersion: "18.5", connection: .usb, backend: .devicectl)
    let wifi = Device(id: "W", name: "Wi-Fi iPhone", osVersion: "26.5", connection: .wifi, backend: .devicectl)

    func info(_ messages: String...) -> DevicectlBackend.ErrorInfo {
        .init(chain: [.init(domain: "com.apple.dt.CoreDeviceError", code: 1, messages: messages)])
    }

    @Test func deviceNotFoundUsesTheVerifiedCoreDeviceCode() throws {
        let json = try #require(try JSONSerialization.jsonObject(with: Fixture.data("devicectl-error-device-not-found.json")) as? [String: Any])
        let error = ErrorTranslator.translate(devicectl: DevicectlBackend.errorInfo(in: json), output: "", device: usb)
        #expect(error.kind == .deviceNotFound)
        #expect(error.raw.contains("CoreDeviceError 1000"))
        // The same code on a Wi-Fi device means it can't be reached.
        #expect(ErrorTranslator.translate(devicectl: DevicectlBackend.errorInfo(in: json), output: "", device: wifi).kind == .wifiUnreachable)
    }

    @Test(arguments: [
        ("The operation failed since Developer Mode is turned off on the device.", DeployError.Kind.developerModeOff),
        ("The operation failed since the device is locked.", .deviceLocked),
        ("A valid provisioning profile for this executable was not found.", .deviceNotInProfile),
        ("This provisioning profile has expired.", .profileExpired),
        ("The identity used to sign the executable is no longer valid.", .profileExpired),
        ("No space is available on the device.", .insufficientSpace),
        ("The host is not paired with the device.", .notPaired),
    ])
    func knownDevicectlMessages(message: String, kind: DeployError.Kind) {
        let error = ErrorTranslator.translate(devicectl: info(message), output: "", device: usb)
        #expect(error.kind == kind)
        #expect(error.raw.contains(message))
        #expect(!error.recovery.isEmpty)
    }

    @Test func matchesMessagesDeepInTheUnderlyingChain() {
        let chained = DevicectlBackend.ErrorInfo(chain: [
            .init(domain: "com.apple.dt.CoreDeviceError", code: 3002, messages: ["Failed to install the app on the device."]),
            .init(domain: "com.apple.dt.MobileInstallation", code: -1, messages: ["This app cannot be installed on this device."]),
        ])
        #expect(ErrorTranslator.translate(devicectl: chained, output: "", device: usb).kind == .deviceNotInProfile)
    }

    @Test func unknownDevicectlErrorKeepsTheInnermostMessageAndRawChain() {
        let chained = DevicectlBackend.ErrorInfo(chain: [
            .init(domain: "com.apple.dt.CoreDeviceError", code: 3002, messages: ["Failed to install the app on the device."]),
            .init(domain: "SomeDomain", code: 42, messages: ["Something unusual happened."]),
        ])
        let error = ErrorTranslator.translate(devicectl: chained, output: "", device: usb)
        #expect(error.kind == .unknown)
        #expect(error.title == "Something unusual happened.")
        #expect(error.raw.contains("SomeDomain 42"))
    }

    @Test func wifiTimeoutsAndLostConnectionsGetWiFiMessages() {
        #expect(ErrorTranslator.translate(devicectl: info("The operation timed out."), output: "", device: wifi).kind == .wifiTimeout)
        #expect(ErrorTranslator.translate(devicectl: info("The connection was lost."), output: "", device: wifi).kind == .wifiUnreachable)
        // The same wording on USB is not blamed on Wi-Fi.
        #expect(ErrorTranslator.translate(devicectl: info("The operation timed out."), output: "", device: usb).kind == .unknown)
    }

    @Test func specificCausesWinOverWiFiGuesses() {
        let error = ErrorTranslator.translate(devicectl: info("The operation failed since the device is locked. Timed out."), output: "", device: wifi)
        #expect(error.kind == .deviceLocked)
    }

    @Test func iosDeployOutputIsTranslated() {
        let output = """
        [ 52%] CreatingStagingDirectory
        Error 0xe8008015: A valid provisioning profile for this executable was not found. AMDeviceSecureInstallApplication(0, device, url, options, install_callback, 0)
        """
        let error = ErrorTranslator.translate(iosDeployOutput: output, exitStatus: 253, device: usb)
        #expect(error.kind == .deviceNotInProfile)
        #expect(error.raw.contains("0xe8008015"))
    }

    @Test func unknownIOSDeployFailureShowsTheLastErrorLine() {
        let output = "[ 10%] Copying\nerror: something odd\n"
        let error = ErrorTranslator.translate(iosDeployOutput: output, exitStatus: 1, device: usb)
        #expect(error.kind == .unknown)
        #expect(error.title == "error: something odd")
        #expect(ErrorTranslator.translate(iosDeployOutput: "", exitStatus: 7, device: usb).title.contains("exit code 7"))
    }

    @Test func titlesNameTheDevice() {
        #expect(ErrorTranslator.make(.deviceLocked, device: usb, raw: "").title == "Test iPhone is locked")
        #expect(ErrorTranslator.make(.deviceLocked, device: nil, raw: "").title == "the device is locked")
    }
}
