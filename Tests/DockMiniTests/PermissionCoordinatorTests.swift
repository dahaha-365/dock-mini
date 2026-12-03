import XCTest
@testable import DockMini

@MainActor
final class PermissionCoordinatorTests: XCTestCase {
    final class StubPermissions: PermissionManaging {
        var onSettingsOpenFailed: ((PrivacySettingsPane) -> Void)?
        var inputMonitoring = false
        var accessibility = false
        var screenRecording = true
        func accessibilityAuthorized() -> Bool { accessibility }
        func requestAccessibilityAccess() -> Bool { accessibility }
        func openAccessibilitySettings() {}
        func inputMonitoringAuthorized() -> Bool { inputMonitoring }
        func requestInputMonitoringAccess() -> Bool { inputMonitoring }
        func openInputMonitoringSettings() {}
        func screenRecordingAuthorized() -> Bool { screenRecording }
        func requestScreenRecordingAccess() -> Bool { screenRecording }
        func openScreenRecordingSettings() {}
    }

    func testRefreshPublishesGrantsAndNotifiesOnPinningChange() {
        let permissions = StubPermissions()
        let coordinator = PermissionCoordinator(permissionManager: permissions)
        var changeCount = 0
        coordinator.onPinningPermissionChanged = { changeCount += 1 }

        // First refresh: both pinning grants go from false(initial) to false(stub), so no change yet.
        coordinator.refreshStatuses()
        XCTAssertFalse(coordinator.isInputMonitoringAuthorized)
        XCTAssertFalse(coordinator.allAuthorized)
        XCTAssertEqual(changeCount, 0)

        // Granting Input Monitoring flips a pinning grant and must notify the owner once.
        permissions.inputMonitoring = true
        coordinator.refreshStatuses()
        XCTAssertTrue(coordinator.isInputMonitoringAuthorized)
        XCTAssertEqual(changeCount, 1)

        permissions.accessibility = true
        coordinator.refreshStatuses()
        XCTAssertTrue(coordinator.allAuthorized)
        XCTAssertEqual(changeCount, 2)
    }

    func testPromptHintClearsOnceItsPaneIsAuthorized() {
        let permissions = StubPermissions()
        let coordinator = PermissionCoordinator(permissionManager: permissions)
        coordinator.requestScreenRecording()
        // The stub reports screen recording as already granted, so no hint should remain.
        XCTAssertNil(coordinator.promptHint)
        XCTAssertTrue(coordinator.isScreenRecordingAuthorized)
    }

    func testShutdownCancelsRefreshTasksWithoutCrash() {
        let coordinator = PermissionCoordinator(permissionManager: StubPermissions())
        coordinator.startStatusRefresh()
        coordinator.shutdown()
    }
}
