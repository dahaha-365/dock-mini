import XCTest
@testable import DockMini

final class DockLanguageMatcherTests: XCTestCase {
    func testMatchesSupportedSystemLanguages() {
        XCTAssertEqual(DockLanguageMatcher.match(preferredLanguages: ["fr-FR"]), .french)
        XCTAssertEqual(DockLanguageMatcher.match(preferredLanguages: ["de-DE"]), .german)
        XCTAssertEqual(DockLanguageMatcher.match(preferredLanguages: ["ja-JP"]), .japanese)
        XCTAssertEqual(DockLanguageMatcher.match(preferredLanguages: ["ko-KR"]), .korean)
        XCTAssertEqual(DockLanguageMatcher.match(preferredLanguages: ["es-MX"]), .spanish)
    }

    func testChineseVariantsUseScriptThenRegion() {
        XCTAssertEqual(DockLanguageMatcher.match(preferredLanguages: ["zh-Hans-CN"]), .simplifiedChinese)
        XCTAssertEqual(DockLanguageMatcher.match(preferredLanguages: ["zh-Hant-TW"]), .traditionalChinese)
        XCTAssertEqual(DockLanguageMatcher.match(preferredLanguages: ["zh-HK"]), .traditionalChinese)
        XCTAssertEqual(DockLanguageMatcher.match(preferredLanguages: ["zh-Hans-TW"]), .simplifiedChinese)
        XCTAssertEqual(DockLanguageMatcher.match(preferredLanguages: ["zh-CN"]), .simplifiedChinese)
    }

    func testAnyEnglishVariantMatchesEnglishUS() {
        XCTAssertEqual(DockLanguageMatcher.match(preferredLanguages: ["en-GB"]), .englishUS)
    }

    func testFirstSupportedPreferredLanguageWins() {
        XCTAssertEqual(DockLanguageMatcher.match(preferredLanguages: ["it-IT", "ko-KR", "fr-FR"]), .korean)
    }

    func testUnsupportedLanguagesFallBackToEnglishUS() {
        XCTAssertEqual(DockLanguageMatcher.match(preferredLanguages: ["it-IT", "pt-BR"]), .englishUS)
        XCTAssertEqual(DockLanguageMatcher.match(preferredLanguages: []), .englishUS)
    }

    func testPickerOrderPutsSystemMatchFirstThenEnglishFallback() {
        let order = DockLanguageMatcher.pickerOrder(systemMatch: .japanese)

        XCTAssertEqual(Array(order.prefix(2)), [.japanese, .englishUS])
        XCTAssertEqual(Set(order), Set(DockLanguage.allCases))
        XCTAssertEqual(order.count, DockLanguage.allCases.count)
    }

    func testPickerOrderForEnglishMatchHasNoDuplicate() {
        let order = DockLanguageMatcher.pickerOrder(systemMatch: .englishUS)

        XCTAssertEqual(order.first, .englishUS)
        XCTAssertEqual(order.count, DockLanguage.allCases.count)
    }
}
