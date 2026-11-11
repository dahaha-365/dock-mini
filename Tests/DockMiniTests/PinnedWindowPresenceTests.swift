import XCTest
@testable import DockMini

final class PinnedWindowPresenceTests: XCTestCase {
    func testTerminatedProcessRemovesImmediately() {
        XCTAssertEqual(
            PinnedWindowPresence.decision(processRunning: false, windowPresent: false, consecutiveMisses: 0),
            .remove
        )
    }

    func testPresentWindowKeepsItAndResetsMisses() {
        XCTAssertEqual(
            PinnedWindowPresence.decision(processRunning: true, windowPresent: true, consecutiveMisses: 1),
            .keep(consecutiveMisses: 0)
        )
    }

    func testSingleMissIsTolerated() {
        XCTAssertEqual(
            PinnedWindowPresence.decision(processRunning: true, windowPresent: false, consecutiveMisses: 0),
            .keep(consecutiveMisses: 1)
        )
    }

    func testConsecutiveMissesRemoveTheItem() {
        XCTAssertEqual(
            PinnedWindowPresence.decision(processRunning: true, windowPresent: false, consecutiveMisses: 1),
            .remove
        )
    }
}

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
