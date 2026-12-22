import Carbon.HIToolbox
import XCTest
@testable import DockMini

final class GlobalHotKeyRegistrationTests: XCTestCase {
    func testAnEnabledShortcutThatRegistersIsReportedAsRegistered() {
        XCTAssertEqual(GlobalHotKeyRegistrationPolicy.state(isEnabled: true, status: noErr), .registered)
    }

    func testAShortcutAnotherAppOwnsIsReportedAsAConflict() {
        XCTAssertEqual(
            GlobalHotKeyRegistrationPolicy.state(isEnabled: true, status: OSStatus(eventHotKeyExistsErr)),
            .conflict
        )
    }

    /// A registration that fails for another reason is not a conflict: the shortcut silently does
    /// nothing, so it has to be reported instead of being shown as usable.
    func testAnotherRegistrationFailureIsReportedAsAFailure() {
        XCTAssertEqual(GlobalHotKeyRegistrationPolicy.state(isEnabled: true, status: OSStatus(-9876)), .failed)
    }

    func testADisabledShortcutIsReportedAsDisabled() {
        XCTAssertEqual(GlobalHotKeyRegistrationPolicy.state(isEnabled: false, status: noErr), .disabled)
    }
}
