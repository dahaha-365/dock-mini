import XCTest
@testable import DockMini

final class PinShortcutMenuTests: XCTestCase {
    func testLetterShortcutMapsToNativeKeyEquivalent() {
        let shortcut = PinShortcut.defaultValue

        XCTAssertEqual(shortcut.menuKeyEquivalent, "p")
        XCTAssertEqual(shortcut.menuModifierFlags, [.control, .command])
    }

    func testNonLetterShortcutHasNoKeyEquivalent() {
        XCTAssertNil(PinShortcut(keyCode: 122, modifiers: PinShortcut.commandModifier, keyLabel: "F1").menuKeyEquivalent)
    }

    func testDisabledShortcutHasNoKeyEquivalentOrModifiers() {
        XCTAssertNil(PinShortcut.disabled.menuKeyEquivalent)
        XCTAssertEqual(PinShortcut.disabled.menuModifierFlags, [])
    }
}
