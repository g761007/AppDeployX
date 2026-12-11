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
}
