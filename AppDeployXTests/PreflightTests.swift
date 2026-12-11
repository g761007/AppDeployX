import Foundation
import Testing
@testable import AppDeployX

struct PreflightTests {
    func app(minOS: String? = nil, families: Set<Int> = []) -> AppBundleInfo {
        var info = AppBundleInfo(bundleIdentifier: "com.example.demo", displayName: "Demo")
        info.minimumOSVersion = minOS
        info.deviceFamilies = families
        return info
    }

    func device(os: String, kind: DeviceKind? = .iPhone) -> Device {
        var d = Device(id: "A", name: "Test Phone", osVersion: os, backend: .devicectl)
        d.kind = kind
        return d
    }

    @Test(arguments: [
        ("17", "17.0.0", ComparisonResult.orderedSame),
        ("16.7", "17.0", .orderedAscending),
        ("17.0.1", "17", .orderedDescending),
        ("18.10", "18.9", .orderedDescending),   // numeric, not text order
        ("27.2.1", "27.2", .orderedDescending),
    ])
    func comparesVersionsNumerically(a: String, b: String, expected: ComparisonResult) {
        #expect(Preflight.compareVersions(a, b) == expected)
    }

    @Test func olderIOSThanTheMinimumIsAProblem() {
        let problem = Preflight.problem(device: device(os: "16.7"), app: app(minOS: "17.0"))
        #expect(problem == "Needs iOS 17.0; Test Phone has iOS 16.7.")
        #expect(Preflight.problem(device: device(os: "17.0"), app: app(minOS: "17.0")) == nil)
        #expect(Preflight.problem(device: device(os: "17"), app: app(minOS: "17.0.0")) == nil)
    }

    @Test func iPhoneOnlyAppOnAnIPadIsAProblemButUniversalIsNot() {
        let iPad = device(os: "18.0", kind: .iPad)
        #expect(Preflight.problem(device: iPad, app: app(families: [1]))?.contains("supports iPhone only") == true)
        #expect(Preflight.problem(device: iPad, app: app(families: [1, 2])) == nil)
        #expect(Preflight.problem(device: device(os: "18.0"), app: app(families: [2]))?.contains("supports iPad only") == true)
    }

    @Test func unknownValuesNeverBlock() {
        // No MinimumOSVersion / UIDeviceFamily in the app, or no OS version / type for the device.
        #expect(Preflight.problem(device: device(os: "16.0"), app: app()) == nil)
        #expect(Preflight.problem(device: device(os: "unknown"), app: app(minOS: "17.0")) == nil)
        #expect(Preflight.problem(device: device(os: "18.0", kind: nil), app: app(families: [2])) == nil)
    }
}
