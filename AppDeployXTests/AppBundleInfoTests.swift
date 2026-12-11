import Foundation
import Testing
@testable import AppDeployX

struct AppBundleInfoTests {
    func makeApp(_ plist: [String: Any]?, format: PropertyListSerialization.PropertyListFormat = .xml) throws -> URL {
        let app = FileManager.default.temporaryDirectory
            .appendingPathComponent("AppBundleInfoTests-\(UUID().uuidString)")
            .appendingPathComponent("Demo.app")
        try FileManager.default.createDirectory(at: app, withIntermediateDirectories: true)
        if let plist {
            let data = try PropertyListSerialization.data(fromPropertyList: plist, format: format, options: 0)
            try data.write(to: app.appendingPathComponent("Info.plist"))
        }
        return app
    }

    @Test func readsBundleIdentifierFromXMLPlistAtTheBundleRoot() throws {
        let app = try makeApp(["CFBundleIdentifier": "com.example.demo", "CFBundleDisplayName": "Demo"])
        #expect(try AppBundleInfo.read(appURL: app) == AppBundleInfo(bundleIdentifier: "com.example.demo", displayName: "Demo"))
    }

    @Test func readsBinaryPlistAndFallsBackToBundleName() throws {
        let app = try makeApp(["CFBundleIdentifier": "com.example.bin", "CFBundleName": "Bin"], format: .binary)
        #expect(try AppBundleInfo.read(appURL: app) == AppBundleInfo(bundleIdentifier: "com.example.bin", displayName: "Bin"))
    }

    @Test func missingIdentifierOrPlistThrows() throws {
        let noID = try makeApp(["CFBundleName": "NoID"])
        #expect(throws: (any Error).self) { try AppBundleInfo.read(appURL: noID) }
        let noPlist = try makeApp(nil)
        #expect(throws: (any Error).self) { try AppBundleInfo.read(appURL: noPlist) }
        #expect(throws: (any Error).self) { try AppBundleInfo.read(appURL: URL(fileURLWithPath: "/nonexistent/X.app")) }
    }

    @Test func readsVersionMinimumOSAndDeviceFamilies() throws {
        let app = try makeApp([
            "CFBundleIdentifier": "com.example.demo",
            "CFBundleShortVersionString": "9.2.2", "CFBundleVersion": "1430",
            "MinimumOSVersion": "15.0", "UIDeviceFamily": [1, 2],
        ])
        let info = try AppBundleInfo.read(appURL: app)
        #expect(info.version == "9.2.2" && info.build == "1430")
        #expect(info.versionText == "9.2.2 (1430)")
        #expect(info.minimumOSVersion == "15.0")
        #expect(info.deviceFamilies == [1, 2])
    }

    @Test func missingOptionalKeysStayEmpty() throws {
        let info = try AppBundleInfo.read(appURL: try makeApp(["CFBundleIdentifier": "com.example.demo"]))
        #expect(info.version == nil && info.minimumOSVersion == nil && info.versionText == nil)
        #expect(info.deviceFamilies.isEmpty)
        #expect(info.buildDate == nil)   // unsigned bundle: no CodeResources
    }

    @Test func versionTextAvoidsRepeatingAnEqualBuildNumber() {
        var info = AppBundleInfo(bundleIdentifier: "x", displayName: nil)
        info.version = "1.0"; info.build = "1.0"
        #expect(info.versionText == "1.0")
    }

    @Test func buildDateComesFromCodeResourcesNotInfoPlist() throws {
        let app = try makeApp(["CFBundleIdentifier": "com.example.demo"])
        let signature = app.appendingPathComponent("_CodeSignature")
        try FileManager.default.createDirectory(at: signature, withIntermediateDirectories: true)
        let resources = signature.appendingPathComponent("CodeResources")
        try Data().write(to: resources)
        let signedAt = Date(timeIntervalSince1970: 1_800_000_000)
        let plistTime = Date(timeIntervalSince1970: 1_700_000_000)
        try FileManager.default.setAttributes([.modificationDate: signedAt], ofItemAtPath: resources.path)
        try FileManager.default.setAttributes([.modificationDate: plistTime], ofItemAtPath: app.appendingPathComponent("Info.plist").path)
        #expect(try AppBundleInfo.read(appURL: app).buildDate == signedAt)
    }
}
