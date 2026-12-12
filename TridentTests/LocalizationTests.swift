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
