import Foundation
import Testing
@testable import Trident

/// The interface is English (development language) and Traditional Chinese (zh-Hant).
struct LocalizationTests {
    /// The scheme runs tests in English so text checks do not depend on the Mac's language.
    @Test func testsRunInEnglish() {
        #expect(Bundle.main.preferredLocalizations.first == "en")
        #expect(String(localized: "Check for Updates…") == "Check for Updates…")
    }

    @Test func traditionalChineseIsBuiltIntoTheApp() throws {
        let path = try #require(Bundle.main.path(forResource: "zh-Hant", ofType: "lproj"))
        let zh = try #require(Bundle(path: path))
        #expect(zh.localizedString(forKey: "Check for Updates…", value: nil, table: nil) == "檢查更新⋯")
    }
}

struct TraditionalChineseStatusTests {
    func zh(_ key: String) throws -> String {
        let path = try #require(Bundle.main.path(forResource: "zh-Hant", ofType: "lproj"))
        let bundle = try #require(Bundle(path: path))
        return bundle.localizedString(forKey: key, value: "MISSING", table: nil)
    }

    /// Positional arguments keep their meaning when the Chinese sentence reorders them.
    @Test func retryWithANewBuildReadsLikeTheSpec() throws {
        let format = try zh("%@ was just built (%@). The last batch was (%@): retrying installs %@.")
        #expect(String(format: format, "Lumen", "319", "318", "319") == "Lumen 剛建置 (319)。上一批是 (318)：重試會改裝 319。")
    }

    @Test func countsReadLikeTheSpec() throws {
        let format = try zh("%lld connected · %lld checked: %lld will install · %lld skipped")
        #expect(String(format: format, 3, 3, 2, 1) == "3 台連線 · 3 勾選：2 會安裝 · 1 略過")
    }
}

/// Owner requirement: a missing zh-Hant translation must fail a test.
///
/// Xcode extracts every localizable string of the app into `*.stringsdata` files while it
/// builds (command-line builds do not write them into the catalog). This test reads those
/// files from the build folder next to the test bundle and checks each key against the
/// source catalog: it needs a zh-Hant translation (or `shouldTranslate: false` for format
/// glue such as "%@ · %@") whose format specifiers match the English key.
struct TranslationCoverageTests {
    static let catalogURL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Trident/Resources/Localizable.xcstrings")

    /// `…/Build/Intermediates.noindex/Trident.build/<config>/Trident.build/Objects-normal/<arch>`
    static func extractedKeys() throws -> [String: String] {
        final class Token {}
        let path = Bundle(for: Token.self).bundleURL.path
        let build = try #require(path.range(of: "/Build/Products/"), "test bundle is not in a build folder: \(path)")
        let root = URL(fileURLWithPath: String(path[..<build.lowerBound])).appendingPathComponent("Build/Intermediates.noindex/Trident.build")
        var keys: [String: String] = [:]
        let enumerator = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)
        while let url = enumerator?.nextObject() as? URL {
            guard url.pathExtension == "stringsdata", url.path.contains("/Trident.build/Objects-normal/") else { continue }
            let json = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any]
            let tables = json?["tables"] as? [String: [[String: Any]]] ?? [:]
            for entry in tables["Localizable"] ?? [] {
                if let key = entry["key"] as? String { keys[key] = url.deletingPathExtension().lastPathComponent }
            }
        }
        return keys
    }

    static func specifiers(_ s: String) -> [String] {
        let regex = try! NSRegularExpression(pattern: "%(?:\\d+\\$)?(lld|@|d|ld|f)")
        return regex.matches(in: s, range: NSRange(s.startIndex..., in: s)).map {
            String(s[Range($0.range(at: 1), in: s)!])
        }.sorted()
    }

    @Test func everyInterfaceStringHasATraditionalChineseTranslation() throws {
        let keys = try Self.extractedKeys()
        #expect(keys.count > 100, "found only \(keys.count) extracted strings; was the app built?")
        let catalog = try JSONSerialization.jsonObject(with: Data(contentsOf: Self.catalogURL)) as? [String: Any]
        let strings = try #require(catalog?["strings"] as? [String: [String: Any]])
        for (key, file) in keys.sorted(by: { $0.key < $1.key }) {
            let entry = strings[key]
            if entry?["shouldTranslate"] as? Bool == false { continue }
            let locs = entry?["localizations"] as? [String: Any]
            let unit = (locs?["zh-Hant"] as? [String: Any])?["stringUnit"] as? [String: Any]
            let value = unit?["value"] as? String ?? ""
            #expect(!value.isEmpty && unit?["state"] as? String == "translated", "\(file): no zh-Hant for \"\(key)\"")
            if !value.isEmpty {
                #expect(Self.specifiers(value) == Self.specifiers(key), "\(file): zh-Hant arguments differ for \"\(key)\"")
            }
        }
    }
}
