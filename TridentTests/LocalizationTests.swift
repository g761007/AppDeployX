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
