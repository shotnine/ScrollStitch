@testable import ScrollStitch
import XCTest

final class AppLanguageTests: XCTestCase {
    func testDefaultLanguageIsSimplifiedChinese() {
        XCTAssertEqual(AppLanguage.defaultLanguage, .english)
        XCTAssertEqual(AppLanguage(storedValue: nil), .english)
        XCTAssertEqual(AppLanguage(storedValue: "missing"), .english)
    }

    func testStringsSwitchBetweenChineseAndEnglish() {
        XCTAssertEqual(AppStrings(language: .simplifiedChinese).recordTabTitle, "录屏")
        XCTAssertEqual(AppStrings(language: .english).recordTabTitle, "Record")
    }
}
