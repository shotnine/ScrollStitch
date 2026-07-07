@testable import ScrollStitch
import XCTest

final class AppLanguageTests: XCTestCase {
    func testDefaultLanguageIsSimplifiedChinese() {
        XCTAssertEqual(AppLanguage.defaultLanguage, .simplifiedChinese)
        XCTAssertEqual(AppLanguage(storedValue: nil), .simplifiedChinese)
        XCTAssertEqual(AppLanguage(storedValue: "missing"), .simplifiedChinese)
    }

    func testStringsSwitchBetweenChineseAndEnglish() {
        XCTAssertEqual(AppStrings(language: .simplifiedChinese).recordTabTitle, "录屏")
        XCTAssertEqual(AppStrings(language: .english).recordTabTitle, "Record")
    }
}
