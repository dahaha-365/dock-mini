import XCTest
@testable import DockMini

final class DockConfigurationTests: XCTestCase {
    func testDefaultConfigurationIsSane() {
        let configuration = DockConfiguration()
        XCTAssertEqual(configuration.edge, .left)
        XCTAssertEqual(configuration.dockLength, 360)
        XCTAssertEqual(configuration.thickness, 68)
        XCTAssertEqual(configuration.iconSize, 42)
        XCTAssertEqual(configuration.itemSpacing, 8)
        XCTAssertEqual(configuration.revealStrip, 4)
        XCTAssertEqual(configuration.hideDelay, 0.5)
        XCTAssertGreaterThan(configuration.dockLength, configuration.thickness)
        XCTAssertGreaterThan(configuration.iconSize, 0)
        XCTAssertTrue(configuration.autoHide)
        XCTAssertTrue(configuration.showsWindowTitles)
        XCTAssertEqual(configuration.previewMode, .pinnedSnapshot)
        XCTAssertEqual(configuration.language, DockLanguageMatcher.systemMatch)
        XCTAssertTrue(configuration.automaticallySizesPreviewHeight)
        XCTAssertEqual(configuration.pinShortcut, .defaultValue)
        XCTAssertEqual(configuration.pinShortcut.displayName, "⌃⌘P")
    }

    func testConfigurationRoundTrips() throws {
        let original = DockConfiguration(
            edge: .bottom,
            dockLength: 420,
            thickness: 72,
            showsWindowTitles: false,
            previewMode: .pinnedSnapshot,
            previewPanelWidth: 480,
            language: .japanese
        )
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(DockConfiguration.self, from: data)
        XCTAssertEqual(decoded, original)
    }

    func testExplicitLivePreviewPreferenceIsPreserved() throws {
        let configuration = DockConfiguration(previewMode: .live)
        let data = try JSONEncoder().encode(configuration)
        let decoded = try JSONDecoder().decode(DockConfiguration.self, from: data)

        XCTAssertEqual(decoded.previewMode, .live)
    }

    func testDisabledPreviewPreferenceIsPreserved() throws {
        let configuration = DockConfiguration(previewMode: .disabled)
        let data = try JSONEncoder().encode(configuration)
        let decoded = try JSONDecoder().decode(DockConfiguration.self, from: data)

        XCTAssertEqual(decoded.previewMode, .disabled)
    }

    func testOnlyDisabledPreviewModeSuppressesThePreview() {
        XCTAssertFalse(WindowPreviewMode.disabled.showsPreview)
        XCTAssertTrue(WindowPreviewMode.live.showsPreview)
        XCTAssertTrue(WindowPreviewMode.pinnedSnapshot.showsPreview)
    }

    func testOlderConfigurationDefaultsNewOptions() throws {
        let data = Data("{\"edge\":\"left\",\"dockLength\":360,\"thickness\":68}".utf8)
        let configuration = try JSONDecoder().decode(DockConfiguration.self, from: data)
        XCTAssertTrue(configuration.showsWindowTitles)
        XCTAssertEqual(configuration.previewMode, .pinnedSnapshot)
        XCTAssertEqual(configuration.previewPanelWidth, 360)
        XCTAssertEqual(configuration.edgePosition, 0.5)
        XCTAssertEqual(configuration.language, DockLanguageMatcher.systemMatch)
        XCTAssertEqual(configuration.pinShortcut, .defaultValue)
        XCTAssertTrue(configuration.automaticallySizesPreviewHeight)
    }

    func testPreviewPanelWidthIsClamped() {
        XCTAssertEqual(DockConfiguration(previewPanelWidth: 100).previewPanelWidth, DockConfiguration.previewPanelWidthRange.lowerBound)
        XCTAssertEqual(DockConfiguration(previewPanelWidth: 900).previewPanelWidth, DockConfiguration.previewPanelWidthRange.upperBound)
        XCTAssertEqual(DockConfiguration(previewPanelWidth: .infinity).previewPanelWidth, DockConfiguration.previewPanelWidthRange.lowerBound)
    }

    func testPreviewPanelHeightCanBeManuallySetAndIsClamped() {
        XCTAssertEqual(DockConfiguration(previewPanelHeight: 100).previewPanelHeight, DockConfiguration.previewPanelHeightRange.lowerBound)
        XCTAssertEqual(DockConfiguration(previewPanelHeight: 900).previewPanelHeight, DockConfiguration.previewPanelHeightRange.upperBound)
        XCTAssertEqual(DockConfiguration(previewPanelHeight: .infinity).previewPanelHeight, DockConfiguration.previewPanelHeightRange.lowerBound)
    }

    func testPinShortcutConfigurationRoundTrips() throws {
        let shortcut = PinShortcut(keyCode: 12, modifiers: PinShortcut.commandModifier | PinShortcut.optionModifier, keyLabel: "Q")
        let configuration = DockConfiguration(pinShortcut: shortcut)
        let data = try JSONEncoder().encode(configuration)
        XCTAssertEqual(try JSONDecoder().decode(DockConfiguration.self, from: data).pinShortcut, shortcut)
        XCTAssertEqual(PinShortcut.disabled.isEnabled, false)
    }

    func testPinShortcutDecodesLegacyPresetValues() throws {
        let data = Data("\"commandOptionP\"".utf8)
        let shortcut = try JSONDecoder().decode(PinShortcut.self, from: data)
        XCTAssertEqual(shortcut.displayName, "⌥⌘P")
    }

    func testPinShortcutRequiresModifiersAndFormatsCustomCombination() {
        let invalid = PinShortcut(keyCode: 12, modifiers: 0, keyLabel: "Q")
        let custom = PinShortcut(
            keyCode: 12,
            modifiers: PinShortcut.commandModifier | PinShortcut.controlModifier | PinShortcut.shiftModifier,
            keyLabel: "q"
        )
        XCTAssertFalse(invalid.isEnabled)
        XCTAssertEqual(custom.displayName, "⌃⇧⌘Q")
    }

    func testPreviewPanelGeometryAdaptsToImageAspectRatioAndScreenBounds() {
        let wide = WindowPreviewGeometry.layout(panelWidth: 400, imageAspectRatio: 2, availableWidth: 1416, availableHeight: 876)
        let portrait = WindowPreviewGeometry.layout(panelWidth: 400, imageAspectRatio: 0.5, availableWidth: 1416, availableHeight: 876)

        XCTAssertEqual(wide.panelSize.width, 400)
        XCTAssertEqual(portrait.panelSize.width, 400)
        XCTAssertGreaterThan(portrait.panelSize.height, wide.panelSize.height)
        XCTAssertEqual(portrait.panelSize.height, 300, accuracy: 0.01)

        let fixed = WindowPreviewGeometry.layout(panelWidth: 400, imageAspectRatio: 0.5, availableWidth: 1416, availableHeight: 876, fixedPanelHeight: 300)
        XCTAssertEqual(fixed.panelSize.height, 300)
        XCTAssertEqual(fixed.panelSize.width, 400)

        let constrained = WindowPreviewGeometry.layout(panelWidth: 640, imageAspectRatio: 0.25, availableWidth: 476, availableHeight: 296)
        XCTAssertLessThanOrEqual(constrained.panelSize.width, 500 - 24)
        XCTAssertLessThanOrEqual(constrained.panelSize.height, 320 - 24)
        XCTAssertEqual(WindowPreviewGeometry.normalizedAspectRatio(0.1), WindowPreviewGeometry.minimumAspectRatio)
        XCTAssertEqual(WindowPreviewGeometry.normalizedAspectRatio(8), WindowPreviewGeometry.maximumAspectRatio)
        XCTAssertEqual(WindowPreviewGeometry.normalizedAspectRatio(.nan), 1)
    }

    func testSingleInstanceLockAllowsOnlyOneOwner() throws {
        let lockURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("dock-mini-test-\(UUID().uuidString).lock")
        let firstLock = SingleInstanceLock(lockURL: lockURL)
        let secondLock = SingleInstanceLock(lockURL: lockURL)
        defer { try? FileManager.default.removeItem(at: lockURL) }

        XCTAssertEqual(firstLock.acquire(), .acquired)
        XCTAssertEqual(secondLock.acquire(), .alreadyRunning)

        firstLock.release()
        XCTAssertEqual(secondLock.acquire(), .acquired)
        secondLock.release()
    }

    func testResizeCursorHitZonesMatchPanelEdgesAndCorners() {
        XCTAssertEqual(DockResizeCursorResolver.handle(at: CGPoint(x: 30, y: 2), size: CGSize(width: 68, height: 360), edge: .left, inset: 24), .top)
        XCTAssertEqual(DockResizeCursorResolver.handle(at: CGPoint(x: 64, y: 180), size: CGSize(width: 68, height: 360), edge: .left, inset: 24), .right)
        XCTAssertEqual(DockResizeCursorResolver.handle(at: CGPoint(x: 65, y: 5), size: CGSize(width: 68, height: 360), edge: .left, inset: 24), .topRight)
        XCTAssertNil(DockResizeCursorResolver.handle(at: CGPoint(x: 20, y: 180), size: CGSize(width: 68, height: 360), edge: .left, inset: 24))
        XCTAssertEqual(DockResizeCursorResolver.handle(at: CGPoint(x: 4, y: 180), size: CGSize(width: 68, height: 360), edge: .right, inset: 24), .left)
        XCTAssertEqual(DockResizeCursorResolver.handle(at: CGPoint(x: 5, y: 5), size: CGSize(width: 68, height: 360), edge: .right, inset: 24), .topLeft)
        XCTAssertEqual(DockResizeCursorResolver.handle(at: CGPoint(x: 180, y: 5), size: CGSize(width: 360, height: 68), edge: .bottom, inset: 24), .top)
        XCTAssertEqual(DockResizeCursorResolver.handle(at: CGPoint(x: 3, y: 30), size: CGSize(width: 360, height: 68), edge: .bottom, inset: 24), .left)
        XCTAssertNil(DockResizeCursorResolver.handle(at: CGPoint(x: 180, y: 30), size: CGSize(width: 360, height: 68), edge: .bottom, inset: 24))
    }

    func testLeftDockResizeZonesAreWideAndAvoidItemInterior() {
        let size = CGSize(width: 68, height: 360)

        XCTAssertEqual(DockResizeCursorResolver.handle(at: CGPoint(x: 50, y: 180), size: size, edge: .left, inset: 24), .right)
        XCTAssertEqual(DockResizeCursorResolver.handle(at: CGPoint(x: 10, y: 4), size: size, edge: .left, inset: 24), .top)
        XCTAssertEqual(DockResizeCursorResolver.handle(at: CGPoint(x: 50, y: 12), size: size, edge: .left, inset: 24), .topRight)
        XCTAssertNil(DockResizeCursorResolver.handle(at: CGPoint(x: 30, y: 180), size: size, edge: .left, inset: 24))
    }

    func testAllSupportedLanguagesHaveCompleteCoreTranslationTable() {
        for language in DockLanguage.allCases {
            XCTAssertTrue(
                DockStrings.missingKeys(for: language).isEmpty,
                "Missing translations for \(language.rawValue): \(DockStrings.missingKeys(for: language).map(\.rawValue))"
            )
            if language != .englishUS {
                XCTAssertNotEqual(
                    DockStrings.text(.clearSavedWindowsTitle, language: language),
                    DockStrings.text(.clearSavedWindowsTitle, language: .englishUS),
                    "Missing supplemental dialog translation for \\(language.rawValue)"
                )
            }
        }
    }

    func testDockEdgeSnapChoosesNearestEdgeAndClampsFrame() {
        let visibleFrame = CGRect(x: 100, y: 80, width: 1000, height: 800)
        let dragged = CGRect(x: 350, y: 100, width: 80, height: 420)
        let edge = DockEdgeSnapResolver.edge(for: dragged, in: visibleFrame)
        XCTAssertEqual(edge, .bottom)
        XCTAssertEqual(
            DockEdgeSnapResolver.snappedFrame(
                for: dragged,
                edge: edge,
                configuration: DockConfiguration(edge: edge),
                in: visibleFrame
            ),
            CGRect(x: 210, y: 80, width: 360, height: 68)
        )
    }

    func testDockPanelKeepsClearanceFromAdjacentEdges() {
        let visibleFrame = CGRect(x: 100, y: 80, width: 1000, height: 800)
        let leftPanel = DockPanelGeometry.frame(
            for: DockConfiguration(edge: .left, edgePosition: 0),
            in: visibleFrame
        )
        let rightPanel = DockPanelGeometry.frame(
            for: DockConfiguration(edge: .right, edgePosition: 1),
            in: visibleFrame
        )
        let bottomLeftPanel = DockPanelGeometry.frame(
            for: DockConfiguration(edge: .bottom, edgePosition: 0),
            in: visibleFrame
        )
        let bottomRightPanel = DockPanelGeometry.frame(
            for: DockConfiguration(edge: .bottom, edgePosition: 1),
            in: visibleFrame
        )

        XCTAssertEqual(leftPanel.minY, visibleFrame.minY + DockEdgeSnapResolver.edgeClearance)
        XCTAssertEqual(rightPanel.maxY, visibleFrame.maxY - DockEdgeSnapResolver.edgeClearance)
        XCTAssertEqual(bottomLeftPanel.minX, visibleFrame.minX + DockEdgeSnapResolver.edgeClearance)
        XCTAssertEqual(bottomRightPanel.maxX, visibleFrame.maxX - DockEdgeSnapResolver.edgeClearance)
    }

    func testNormalizedDockPositionSpansTheFullAxisRange() {
        let visibleFrame = CGRect(x: 0, y: 0, width: 1000, height: 800)

        XCTAssertEqual(DockEdgeSnapResolver.normalizedPosition(for: CGRect(x: 0, y: 0, width: 68, height: 360), edge: .left, in: visibleFrame), 0)
        XCTAssertEqual(
            DockEdgeSnapResolver.normalizedPosition(for: CGRect(x: 0, y: 440, width: 68, height: 360), edge: .left, in: visibleFrame),
            1
        )
    }

    func testDockPanelUsesNormalizedPositionAlongSelectedEdge() {
        let configuration = DockConfiguration(edge: .left, edgePosition: 0.25)
        let frame = DockPanelGeometry.frame(for: configuration, in: CGRect(x: 0, y: 0, width: 1000, height: 800))
        XCTAssertEqual(frame.minY, 110, accuracy: 0.01)
    }

    func testReleasedPanelAwayFromCornersKeepsItsExactPosition() {
        let visibleFrame = CGRect(x: 0, y: 0, width: 1000, height: 800)
        let released = CGRect(x: 0, y: 300, width: 68, height: 360)

        let configuration = DockEdgeSnapResolver.configuration(
            from: released,
            existing: DockConfiguration(edge: .bottom, dockLength: 360, thickness: 68),
            edge: .left,
            visibleFrame: visibleFrame
        )
        let snapped = DockPanelGeometry.frame(for: configuration, in: visibleFrame)

        XCTAssertEqual(snapped.minY, 300, accuracy: 0.01)
    }

    func testReleasedPanelInACornerIsPulledBackToClearance() {
        let visibleFrame = CGRect(x: 0, y: 0, width: 1000, height: 800)
        let released = CGRect(x: 0, y: 2, width: 68, height: 360)

        let configuration = DockEdgeSnapResolver.configuration(
            from: released,
            existing: DockConfiguration(edge: .bottom, dockLength: 360, thickness: 68),
            edge: .left,
            visibleFrame: visibleFrame
        )
        let snapped = DockPanelGeometry.frame(for: configuration, in: visibleFrame)

        XCTAssertEqual(snapped.minY, DockEdgeSnapResolver.edgeClearance, accuracy: 0.01)
    }

    func testSystemDisplayRepositionKeepsSavedNormalizedPositionOnEveryEdge() {
        let originalVisibleFrame = CGRect(x: 80, y: 45, width: 1200, height: 840)
        let reopenedVisibleFrame = CGRect(x: 80, y: 70, width: 1200, height: 815)

        for edge in [DockEdge.left, .right, .bottom] {
            let configuration = DockConfiguration(edge: edge, edgePosition: 0.37)
            let originalFrame = DockPanelGeometry.frame(
                for: configuration,
                in: originalVisibleFrame,
                itemCount: 4
            )
            let restored = DockPanelGeometry.frame(
                for: configuration,
                in: reopenedVisibleFrame,
                itemCount: 4
            )
            let repeatedRestore = DockPanelGeometry.frame(
                for: configuration,
                in: reopenedVisibleFrame,
                itemCount: 4
            )

            XCTAssertEqual(
                DockEdgeSnapResolver.normalizedPosition(for: originalFrame, edge: edge, in: originalVisibleFrame),
                configuration.edgePosition,
                accuracy: 0.001,
                "edge: \(edge)"
            )
            XCTAssertEqual(restored, repeatedRestore, "edge: \(edge)")
            XCTAssertEqual(
                DockEdgeSnapResolver.normalizedPosition(for: restored, edge: edge, in: reopenedVisibleFrame),
                configuration.edgePosition,
                accuracy: 0.001,
                "edge: \(edge)"
            )
        }
    }

    func testDockSnappingUsesActualAutoExpandedPanelLengthForEveryEdge() {
        let visibleFrame = CGRect(x: 0, y: 0, width: 1200, height: 900)
        let itemCount = 8
        let existing = DockConfiguration(edge: .left, dockLength: 360, edgePosition: 0.37)
        let sideLength = DockPanelGeometry.panelLength(
            for: existing,
            itemCount: itemCount,
            visibleFrame: visibleFrame
        )

        for edge in [DockEdge.left, .right, .bottom] {
            let releasedFrame: CGRect
            switch edge {
            case .left:
                releasedFrame = CGRect(x: visibleFrame.minX, y: 180, width: 68, height: sideLength)
            case .right:
                releasedFrame = CGRect(x: visibleFrame.maxX - 68, y: 180, width: 68, height: sideLength)
            case .bottom:
                releasedFrame = CGRect(x: 220, y: visibleFrame.minY, width: 748, height: 68)
            }

            let expected = DockEdgeSnapResolver.snappedFrame(
                for: releasedFrame,
                edge: edge,
                configuration: existing,
                in: visibleFrame,
                itemCount: itemCount
            )
            let snappedConfiguration = DockEdgeSnapResolver.configuration(
                from: releasedFrame,
                existing: existing,
                edge: edge,
                visibleFrame: visibleFrame,
                itemCount: itemCount
            )
            let actual = DockPanelGeometry.frame(
                for: snappedConfiguration,
                in: visibleFrame,
                itemCount: itemCount
            )

            XCTAssertEqual(actual.minX, expected.minX, accuracy: 0.01, "edge: \(edge)")
            XCTAssertEqual(actual.minY, expected.minY, accuracy: 0.01, "edge: \(edge)")
            XCTAssertEqual(actual.width, expected.width, accuracy: 0.01, "edge: \(edge)")
            XCTAssertEqual(actual.height, expected.height, accuracy: 0.01, "edge: \(edge)")
        }
    }

    func testPinnedWindowOrderMovesOnlyValidIndices() {
        let items = ["first", "second", "third"]
        XCTAssertEqual(PinnedWindowOrder.movingItem(in: items, from: 0, to: 2), ["second", "third", "first"])
        XCTAssertEqual(PinnedWindowOrder.movingItem(in: items, from: 5, to: 1), items)
    }

    func testPinnedWindowOrderComputesInsertionSlotsFromItemCenters() {
        let centers: [CGFloat] = [40, 100, 160]
        XCTAssertEqual(PinnedWindowOrder.insertionIndex(centers: centers, coordinate: 10), 0)
        XCTAssertEqual(PinnedWindowOrder.insertionIndex(centers: centers, coordinate: 40), 1)
        XCTAssertEqual(PinnedWindowOrder.insertionIndex(centers: centers, coordinate: 69), 1)
        XCTAssertEqual(PinnedWindowOrder.insertionIndex(centers: centers, coordinate: 100), 2)
        XCTAssertEqual(PinnedWindowOrder.insertionIndex(centers: centers, coordinate: 130), 2)
        XCTAssertEqual(PinnedWindowOrder.insertionIndex(centers: centers, coordinate: 190), 3)
        XCTAssertEqual(PinnedWindowOrder.insertionIndex(centers: [], coordinate: 90), 0)
        XCTAssertEqual(PinnedWindowOrder.inserting("new", into: ["first", "last"], at: 1), ["first", "new", "last"])
        XCTAssertEqual(PinnedWindowOrder.inserting("new", into: ["first"], at: -5), ["new", "first"])
        XCTAssertEqual(PinnedWindowOrder.inserting("new", into: ["first"], at: 5), ["first", "new"])
    }

    func testDockItemDragRemovesOnlyWhenReleasedOutsidePanel() {
        let panelFrame = CGRect(x: 100, y: 200, width: 80, height: 360)

        XCTAssertFalse(DockItemDragResolver.shouldRemove(at: CGPoint(x: 140, y: 300), panelFrame: panelFrame))
        XCTAssertTrue(DockItemDragResolver.shouldRemove(at: CGPoint(x: 90, y: 300), panelFrame: panelFrame))
        XCTAssertTrue(DockItemDragResolver.shouldRemove(at: CGPoint(x: 180, y: 300), panelFrame: panelFrame))
    }

    func testPrivacySettingsURLsPreferCurrentPaneAndFallBackForOlderSystems() {
        let modern = PrivacySettingsURLBuilder.urls(for: .inputMonitoring, macOSMajorVersion: 27)
        let legacy = PrivacySettingsURLBuilder.urls(for: .inputMonitoring, macOSMajorVersion: 13)

        XCTAssertEqual(modern.first?.absoluteString, "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_ListenEvent")
        XCTAssertEqual(legacy.first?.absoluteString, "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")
        XCTAssertEqual(legacy.dropFirst().first, modern.first)
        XCTAssertEqual(modern.last?.absoluteString, "x-apple.systempreferences:")
        XCTAssertEqual(legacy.last?.absoluteString, "x-apple.systempreferences:")

        XCTAssertEqual(PrivacySettingsURLBuilder.urls(for: .accessibility, macOSMajorVersion: 27).first?.absoluteString, "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Accessibility")
        XCTAssertEqual(PrivacySettingsURLBuilder.urls(for: .screenRecording, macOSMajorVersion: 27).first?.absoluteString, "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_ScreenCapture")
    }

    func testConfigurationClampsValuesToSupportedRanges() {
        let configuration = DockConfiguration(
            dockLength: 900,
            thickness: 1,
            iconSize: .infinity,
            itemSpacing: -5,
            revealStrip: 100,
            hideDelay: -.infinity
        )

        XCTAssertEqual(configuration.dockLength, DockConfiguration.dockLengthRange.upperBound)
        XCTAssertEqual(configuration.thickness, DockConfiguration.thicknessRange.lowerBound)
        XCTAssertEqual(configuration.iconSize, DockConfiguration.iconSizeRange.lowerBound)
        XCTAssertEqual(configuration.itemSpacing, DockConfiguration.itemSpacingRange.lowerBound)
        XCTAssertEqual(configuration.revealStrip, DockConfiguration.revealStripRange.upperBound)
        XCTAssertEqual(configuration.hideDelay, DockConfiguration.hideDelayRange.lowerBound)
    }

    func testDockPanelGeometryForEachEdge() {
        let visibleFrame = CGRect(x: 100, y: 200, width: 1000, height: 800)
        let left = DockPanelGeometry.frame(for: DockConfiguration(edge: .left), in: visibleFrame)
        let right = DockPanelGeometry.frame(for: DockConfiguration(edge: .right), in: visibleFrame)
        let bottom = DockPanelGeometry.frame(for: DockConfiguration(edge: .bottom), in: visibleFrame)

        XCTAssertEqual(left, CGRect(x: 100, y: 420, width: 68, height: 360))
        XCTAssertEqual(right, CGRect(x: 1032, y: 420, width: 68, height: 360))
        XCTAssertEqual(bottom, CGRect(x: 420, y: 200, width: 360, height: 68))
    }

    func testDockPanelGeometryFitsSmallVisibleFrame() {
        let visibleFrame = CGRect(x: 0, y: 0, width: 200, height: 100)
        let frame = DockPanelGeometry.frame(
            for: DockConfiguration(edge: .right, dockLength: 700, thickness: 100),
            in: visibleFrame
        )

        XCTAssertEqual(frame, CGRect(x: 100, y: 0, width: 100, height: 100))
    }

    func testHiddenDockGeometryLeavesRevealStripAtEachScreenEdge() {
        let screenFrame = CGRect(x: 20, y: 40, width: 1000, height: 800)
        let configuration = DockConfiguration(revealStrip: 6)

        let left = DockPanelGeometry.frame(
            for: configuration,
            in: screenFrame,
            revealed: false
        )
        let right = DockPanelGeometry.frame(
            for: DockConfiguration(edge: .right, revealStrip: 6),
            in: screenFrame,
            revealed: false
        )
        let bottom = DockPanelGeometry.frame(
            for: DockConfiguration(edge: .bottom, revealStrip: 6),
            in: screenFrame,
            revealed: false
        )

        XCTAssertEqual(left.maxX, screenFrame.minX + 6)
        XCTAssertEqual(right.minX, screenFrame.maxX - 6)
        XCTAssertEqual(bottom.minX, screenFrame.minX + 320)
        XCTAssertEqual(bottom.maxX, screenFrame.minX + 680)
        XCTAssertEqual(bottom.minY, screenFrame.minY - 62)
        XCTAssertEqual(left.minX, screenFrame.minX - 62)
        XCTAssertEqual(left.width, 68)
        XCTAssertEqual(right.width, 68)
        XCTAssertEqual(bottom.height, 68)
        XCTAssertEqual(left.height, 360)
        XCTAssertEqual(right.height, 360)
        XCTAssertEqual(bottom.width, 360)
    }

    func testBottomDockHidesOnTheClearAdjacentSideNearCorners() {
        let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let leftDock = DockConfiguration(edge: .bottom, dockLength: 360, edgePosition: 0)
        let rightDock = DockConfiguration(edge: .bottom, dockLength: 360, edgePosition: 1)
        let hiddenAtLeft = DockPanelGeometry.frame(for: leftDock, in: screen, revealed: false)
        let hiddenAtRight = DockPanelGeometry.frame(for: rightDock, in: screen, revealed: false)

        XCTAssertEqual(hiddenAtLeft.minX, screen.minX + 24)
        XCTAssertEqual(hiddenAtLeft.minY, screen.minY - 64)
        XCTAssertEqual(hiddenAtRight.minX, screen.maxX - 384)
        XCTAssertEqual(hiddenAtRight.minY, screen.minY - 64)
    }

    func testResizeHandleModesMatchDockOrientation() {
        XCTAssertEqual(DockResizeResolver.mode(for: .top, edge: .left), .length)
        XCTAssertEqual(DockResizeResolver.mode(for: .right, edge: .left), .thickness)
        XCTAssertEqual(DockResizeResolver.mode(for: .topRight, edge: .left), .lengthAndThickness)
        XCTAssertEqual(DockResizeResolver.mode(for: .left, edge: .bottom), .length)
        XCTAssertEqual(DockResizeResolver.mode(for: .top, edge: .bottom), .thickness)
        XCTAssertEqual(DockResizeResolver.mode(for: .topLeft, edge: .bottom), .lengthAndThickness)
    }

    func testResizeKeepsTheEdgeOppositeTheDraggedHandleStationary() {
        let sideFrame = CGRect(x: 0, y: 200, width: 68, height: 360)
        XCTAssertEqual(DockResizeResolver.origin(for: .top, edge: .left, previousFrame: sideFrame, newLength: 300), 200)
        XCTAssertEqual(DockResizeResolver.origin(for: .bottom, edge: .left, previousFrame: sideFrame, newLength: 420), 140)

        let bottomFrame = CGRect(x: 300, y: 0, width: 360, height: 68)
        XCTAssertEqual(DockResizeResolver.origin(for: .left, edge: .bottom, previousFrame: bottomFrame, newLength: 420), 240)
        XCTAssertEqual(DockResizeResolver.origin(for: .right, edge: .bottom, previousFrame: bottomFrame, newLength: 420), 300)
    }

    func testResizeCursorsMatchHandleAxesAndCornerDirections() {
        XCTAssertEqual(DockResizeCursorResolver.style(for: .top, edge: .left), .vertical)
        XCTAssertEqual(DockResizeCursorResolver.style(for: .right, edge: .left), .horizontal)
        XCTAssertEqual(DockResizeCursorResolver.style(for: .topRight, edge: .left), .diagonalNorthEastSouthWest)
        XCTAssertEqual(DockResizeCursorResolver.style(for: .bottomLeft, edge: .right), .diagonalNorthEastSouthWest)
        XCTAssertEqual(DockResizeCursorResolver.style(for: .topLeft, edge: .bottom), .diagonalNorthWestSouthEast)
    }

    func testRevealStateMachineSchedulesAndCancelsDelayedHide() {
        var state = DockRevealStateMachine()

        XCTAssertEqual(state.handle(.start(autoHide: true)), [.hide])
        XCTAssertEqual(state.handle(.revealRequested), [.reveal])
        XCTAssertEqual(state.handle(.pointerEntered), [])
        XCTAssertEqual(state.handle(.pointerExited(autoHide: true, delay: 0.5)), [.scheduleHide(after: 0.5)])
        XCTAssertEqual(state.handle(.pointerEntered), [.cancelHide])
        XCTAssertTrue(state.isRevealed)
        XCTAssertEqual(state.handle(.hideDelayElapsed), [])
    }

    func testRevealStateMachineRespectsPointerAndAutoHideChanges() {
        var state = DockRevealStateMachine()

        _ = state.handle(.start(autoHide: false))
        XCTAssertEqual(state.handle(.pointerExited(autoHide: false, delay: 0.5)), [])
        XCTAssertEqual(state.handle(.autoHideChanged(enabled: true, delay: 0.5)), [.scheduleHide(after: 0.5)])
        XCTAssertEqual(state.handle(.autoHideChanged(enabled: false, delay: 0.5)), [.cancelHide])
        XCTAssertTrue(state.isRevealed)

        _ = state.handle(.pointerEntered)
        XCTAssertEqual(state.handle(.autoHideChanged(enabled: true, delay: 0.5)), [])
        XCTAssertEqual(state.handle(.pointerExited(autoHide: true, delay: 0.2)), [.scheduleHide(after: 0.2)])
        XCTAssertEqual(state.handle(.autoHideChanged(enabled: true, delay: 0.8)), [.scheduleHide(after: 0.8)])
        XCTAssertEqual(state.handle(.hideDelayElapsed), [.hide])
        XCTAssertFalse(state.isRevealed)
    }

    func testPreviewHoverKeepsDockRevealedUntilPointerLeavesPreview() {
        var state = DockRevealStateMachine()

        _ = state.handle(.start(autoHide: true))
        XCTAssertEqual(state.handle(.pointerEntered), [.reveal])
        XCTAssertEqual(state.handle(.previewEntered), [])
        XCTAssertEqual(state.handle(.pointerExited(autoHide: true, delay: 0.5)), [])
        XCTAssertTrue(state.isRevealed)
        XCTAssertEqual(state.handle(.previewExited(autoHide: true, delay: 0.5)), [.scheduleHide(after: 0.5)])
        XCTAssertEqual(state.handle(.hideDelayElapsed), [.hide])
        XCTAssertFalse(state.isRevealed)
    }

    func testEnteringPreviewAfterHideDeadlineRevealsDockAgain() {
        var state = DockRevealStateMachine()

        _ = state.handle(.start(autoHide: true))
        _ = state.handle(.pointerEntered)
        _ = state.handle(.pointerExited(autoHide: true, delay: 0))
        XCTAssertEqual(state.handle(.hideDelayElapsed), [.hide])
        XCTAssertEqual(state.handle(.previewEntered), [.reveal])
        XCTAssertTrue(state.isRevealed)
    }

    func testLeavingDockForPreviewCancelsPendingHideAndPreviewExitRespectsDockHover() {
        var state = DockRevealStateMachine()

        _ = state.handle(.start(autoHide: true))
        _ = state.handle(.pointerEntered)
        XCTAssertEqual(state.handle(.pointerExited(autoHide: true, delay: 0.5)), [.scheduleHide(after: 0.5)])
        XCTAssertEqual(state.handle(.previewEntered), [.cancelHide])
        XCTAssertEqual(state.handle(.previewExited(autoHide: true, delay: 0.5)), [.scheduleHide(after: 0.5)])
        XCTAssertEqual(state.handle(.pointerEntered), [.cancelHide])
        XCTAssertEqual(state.handle(.previewExited(autoHide: true, delay: 0.5)), [])
        XCTAssertTrue(state.isRevealed)
    }

    func testWindowCandidateResolverSelectsTopmostEligibleWindow() {
        let topmost = makeCandidate(windowID: 10, processIdentifier: 100, bounds: CGRect(x: 0, y: 0, width: 200, height: 200))
        let behind = makeCandidate(windowID: 11, processIdentifier: 101, bounds: CGRect(x: 0, y: 0, width: 200, height: 200))

        XCTAssertEqual(
            WindowCandidateResolver.topmostCandidate(
                at: CGPoint(x: 40, y: 50),
                candidates: [topmost, behind],
                excludingProcessID: 999
            ),
            topmost
        )
        XCTAssertNil(WindowCandidateResolver.topmostCandidate(
            at: CGPoint(x: 40, y: 50),
            candidates: [topmost],
            excludingProcessID: 100
        ))
        XCTAssertNil(WindowCandidateResolver.topmostCandidate(
            at: CGPoint(x: 400, y: 500),
            candidates: [topmost],
            excludingProcessID: 999
        ))
    }

    func testWindowCandidateIdentityRequiresWindowPIDAndBundle() {
        let candidate = makeCandidate(windowID: 10, processIdentifier: 100)
        XCTAssertTrue(WindowCandidateResolver.isCurrent(candidate, among: [candidate]))
        XCTAssertFalse(WindowCandidateResolver.isCurrent(
            candidate,
            among: [makeCandidate(windowID: 10, processIdentifier: 100, bundleIdentifier: "different.bundle")]
        ))
        XCTAssertFalse(WindowCandidateResolver.isCurrent(
            candidate,
            among: [makeCandidate(windowID: 10, processIdentifier: 101)]
        ))
        XCTAssertFalse(WindowCandidateResolver.isCurrent(
            candidate,
            among: [makeCandidate(windowID: 12, processIdentifier: 100)]
        ))
    }

    func testPinnedWindowResolvesOnlyItsExactRuntimeIdentity() {
        let candidate = makeCandidate(windowID: 10, processIdentifier: 100)
        let pinnedWindow = PinnedWindow(candidate: candidate)

        XCTAssertEqual(
            WindowCandidateResolver.currentCandidate(for: pinnedWindow, among: [candidate]),
            candidate
        )
        XCTAssertNil(WindowCandidateResolver.currentCandidate(
            for: pinnedWindow,
            among: [makeCandidate(windowID: 11, processIdentifier: 100)]
        ))
        XCTAssertNil(WindowCandidateResolver.currentCandidate(
            for: pinnedWindow,
            among: [makeCandidate(windowID: 10, processIdentifier: 100, bundleIdentifier: "other.app")]
        ))
        XCTAssertNil(WindowCandidateResolver.currentCandidate(
            for: pinnedWindow,
            among: [candidate, candidate]
        ))
    }

    func testWindowCandidateResolverRejectsAmbiguousAccessibilityMatches() {
        let first = makeCandidate(windowID: 30, processIdentifier: 300)
        let second = makeCandidate(windowID: 31, processIdentifier: 300, title: "Test Window")
        let matchingBounds = CGRect(x: 10, y: 20, width: 300, height: 200)

        XCTAssertNil(WindowCandidateResolver.uniqueCandidate(
            processIdentifier: 300,
            bounds: matchingBounds,
            title: nil,
            among: [first, second]
        ))
        XCTAssertEqual(WindowCandidateResolver.uniqueCandidate(
            processIdentifier: 300,
            bounds: matchingBounds,
            title: "Test Window",
            among: [first, makeCandidate(windowID: 31, processIdentifier: 300, bounds: CGRect(x: 500, y: 20, width: 300, height: 200))]
        ), first)
        XCTAssertNil(WindowCandidateResolver.uniqueCandidate(
            processIdentifier: 301,
            bounds: matchingBounds,
            title: "Test Window",
            among: [first]
        ))
    }

    func testWindowCandidateResolverUsesUniqueTitleWhenBoundsDiffer() {
        let candidate = makeCandidate(
            windowID: 40,
            processIdentifier: 400,
            title: "Document",
            bounds: CGRect(x: 10, y: 20, width: 300, height: 200)
        )
        XCTAssertEqual(WindowCandidateResolver.uniqueCandidate(
            processIdentifier: 400,
            bounds: CGRect(x: 12, y: 20, width: 500, height: 300),
            title: "Document",
            among: [candidate]
        ), candidate)

        let sameTitle = makeCandidate(
            windowID: 41,
            processIdentifier: 400,
            title: "Document",
            bounds: CGRect(x: 600, y: 20, width: 300, height: 200)
        )
        XCTAssertNil(WindowCandidateResolver.uniqueCandidate(
            processIdentifier: 400,
            bounds: CGRect(x: 12, y: 20, width: 500, height: 300),
            title: "Document",
            among: [candidate, sameTitle]
        ))
    }

    func testWindowCandidateResolverUsesUniqueBoundsWhenAXTitleIsUnavailableOrDiffers() {
        let candidate = makeCandidate(
            windowID: 42,
            processIdentifier: 400,
            title: "Sublime Project.sublime-workspace",
            bounds: CGRect(x: 100, y: 120, width: 800, height: 600)
        )

        XCTAssertEqual(WindowCandidateResolver.uniqueCandidate(
            processIdentifier: 400,
            bounds: candidate.bounds,
            title: nil,
            among: [candidate]
        ), candidate)
        XCTAssertEqual(WindowCandidateResolver.uniqueCandidate(
            processIdentifier: 400,
            bounds: candidate.bounds,
            title: "Different AX title representation",
            among: [candidate]
        ), candidate)
    }

    func testWindowCandidateResolverUsesTitleToDisambiguateOverlappingSameSizeWindows() {
        let first = makeCandidate(
            windowID: 42,
            processIdentifier: 400,
            title: "First.sublime-project",
            bounds: CGRect(x: 100, y: 120, width: 800, height: 600)
        )
        let second = makeCandidate(
            windowID: 43,
            processIdentifier: 400,
            title: "Second.sublime-project",
            bounds: first.bounds
        )

        XCTAssertEqual(WindowCandidateResolver.uniqueCandidate(
            processIdentifier: 400,
            bounds: first.bounds,
            title: second.title,
            among: [first, second]
        ), second)
        XCTAssertNil(WindowCandidateResolver.uniqueCandidate(
            processIdentifier: 400,
            bounds: first.bounds,
            title: nil,
            among: [first, second]
        ))
    }

    func testAccessibilityHitCorrelationAllowsDifferentFrameInsets() {
        let candidate = makeCandidate(
            windowID: 50,
            processIdentifier: 500,
            title: "Editor",
            bounds: CGRect(x: 100, y: 100, width: 500, height: 400)
        )
        let accessibilityBounds = CGRect(x: 100, y: 80, width: 500, height: 420)
        let point = CGPoint(x: 250, y: 250)

        XCTAssertTrue(WindowCandidateResolver.accessibilityHitMatches(
            candidate,
            processIdentifier: 500,
            point: point,
            accessibilityBounds: accessibilityBounds,
            title: "Editor",
            among: [candidate]
        ))
        XCTAssertFalse(WindowCandidateResolver.accessibilityHitMatches(
            candidate,
            processIdentifier: 501,
            point: point,
            accessibilityBounds: accessibilityBounds,
            title: "Editor",
            among: [candidate]
        ))
        XCTAssertFalse(WindowCandidateResolver.accessibilityHitMatches(
            candidate,
            processIdentifier: 500,
            point: CGPoint(x: 900, y: 900),
            accessibilityBounds: accessibilityBounds,
            title: "Editor",
            among: [candidate]
        ))
    }

    func testAccessibilityWindowFrameMayExcludeCGHitPoint() {
        let candidate = makeCandidate(
            windowID: 51,
            processIdentifier: 501,
            title: "Editor",
            bounds: CGRect(x: 100, y: 80, width: 500, height: 420)
        )
        XCTAssertTrue(WindowCandidateResolver.accessibilityHitMatches(
            candidate,
            processIdentifier: 501,
            point: CGPoint(x: 120, y: 90),
            accessibilityBounds: CGRect(x: 100, y: 100, width: 500, height: 400),
            title: "Editor",
            among: [candidate]
        ))
    }

    func testAccessibilityFallbackAcceptsOnlyOneSameProcessWindowAtPoint() {
        let candidate = makeCandidate(
            windowID: 60,
            processIdentifier: 600,
            bounds: CGRect(x: 0, y: 0, width: 300, height: 300)
        )
        let point = CGPoint(x: 50, y: 50)
        XCTAssertTrue(WindowCandidateResolver.singleWindowAtPointMatches(
            candidate,
            processIdentifier: 600,
            point: point,
            among: [candidate]
        ))

        let overlapping = makeCandidate(
            windowID: 61,
            processIdentifier: 600,
            bounds: CGRect(x: 0, y: 0, width: 300, height: 300)
        )
        XCTAssertFalse(WindowCandidateResolver.singleWindowAtPointMatches(
            candidate,
            processIdentifier: 600,
            point: point,
            among: [candidate, overlapping]
        ))
    }

    func testWindowDragSessionOnlyAcceptsSufficientDragDroppedOnDock() {
        let candidate = makeCandidate(windowID: 20, processIdentifier: 200)
        var session = WindowDragSession(threshold: 8)

        session.begin(at: .zero, candidate: candidate)
        session.move(to: CGPoint(x: 5, y: 5))
        XCTAssertEqual(session.finish(isDropTarget: true), .dragTooShort)

        session.begin(at: .zero, candidate: candidate)
        session.move(to: CGPoint(x: 8, y: 0))
        XCTAssertEqual(session.finish(isDropTarget: false), .outsideDropTarget)

        session.begin(at: .zero, candidate: nil)
        session.move(to: CGPoint(x: 8, y: 0))
        XCTAssertNil(session.finish(isDropTarget: false))

        session.begin(at: .zero, candidate: nil)
        session.move(to: CGPoint(x: 8, y: 0))
        XCTAssertEqual(session.finish(isDropTarget: true), .noEligibleOrigin)

        session.begin(at: .zero, candidate: candidate)
        session.move(to: CGPoint(x: 0, y: 8))
        XCTAssertEqual(session.finish(isDropTarget: true), .accepted(candidate))

        session.begin(at: .zero, candidate: nil)
        session.move(to: CGPoint(x: 0, y: 8))
        XCTAssertEqual(session.finish(isDropTarget: true), .noEligibleOrigin)
    }

    func testDragFailureStatusesExplainOriginAndStaleWindow() {
        XCTAssertTrue(DragMonitorStatus.windowNotPinned.message.contains("title bar"))
        XCTAssertTrue(DragMonitorStatus.windowNoLongerAvailable.message.contains("Try again"))
    }

    func testPinnedWindowEncodingNeverPersistsRuntimeWindowIdentity() throws {
        let window = PinnedWindow(candidate: makeCandidate(windowID: 99, processIdentifier: 999))
        let data = try JSONEncoder().encode(window)
        let json = try XCTUnwrap(String(data: data, encoding: .utf8))
        XCTAssertFalse(json.contains("runtimeWindowID"))
        XCTAssertFalse(json.contains("processIdentifier"))
        XCTAssertFalse(json.contains("bounds"))
        let decoded = try JSONDecoder().decode(PinnedWindow.self, from: data)
        XCTAssertNil(decoded.runtimeWindowID)
        XCTAssertNil(decoded.processIdentifier)
    }

    func testPinnedWindowEncodingNeverPersistsTheWindowTitle() throws {
        let window = PinnedWindow(candidate: makeCandidate(
            windowID: 5,
            processIdentifier: 6,
            title: "Private Window Name"
        ))
        let data = try JSONEncoder().encode(window)
        let json = try XCTUnwrap(String(data: data, encoding: .utf8))

        XCTAssertFalse(json.contains("Private Window Name"))
        XCTAssertFalse(json.contains("title"))
        XCTAssertNil(try JSONDecoder().decode(PinnedWindow.self, from: data).title)
    }

    /// State written by an earlier version can carry a title. It still has to decode, so a saved
    /// list is never lost by the stricter encoding.
    func testStateThatCarriedATitleStillDecodes() throws {
        let id = UUID()
        let json = """
        {"id":"\(id.uuidString)","bundleIdentifier":"com.example.legacy","title":"Private Window Name","addedAt":700000000}
        """

        let decoded = try JSONDecoder().decode(PinnedWindow.self, from: Data(json.utf8))

        XCTAssertEqual(decoded.id, id)
        XCTAssertEqual(decoded.bundleIdentifier, "com.example.legacy")
        XCTAssertEqual(decoded.title, "Private Window Name")
    }

    func testWindowCaptureTargetRequiresUniqueWindowAndProcessIdentity() {
        let target = WindowCaptureIdentity(windowID: 42, processIdentifier: 700)
        let otherProcess = WindowCaptureIdentity(windowID: 42, processIdentifier: 701)

        XCTAssertEqual(WindowCaptureTargetResolver.uniqueIndex(for: target, among: [otherProcess, target]), 1)
        XCTAssertNil(WindowCaptureTargetResolver.uniqueIndex(for: target, among: [target, target]))
        XCTAssertNil(WindowCaptureTargetResolver.uniqueIndex(for: target, among: [otherProcess]))
    }

    func testDisplayGeometryConvertsBetweenAppKitAndCoreGraphicsCoordinates() {
        let display = DisplayGeometry(
            identifier: 7,
            frame: CGRect(x: 1440, y: -200, width: 1920, height: 1080),
            visibleFrame: CGRect(x: 1440, y: -200, width: 1920, height: 1050),
            coreGraphicsBounds: CGRect(x: 0, y: 1080, width: 1920, height: 1080)
        )
        let appKitRect = CGRect(x: 1500, y: 100, width: 300, height: 200)
        let coreGraphicsRect = display.coreGraphicsRect(fromAppKit: appKitRect)

        XCTAssertEqual(coreGraphicsRect, CGRect(x: 60, y: 1660, width: 300, height: 200))
        XCTAssertEqual(display.appKitRect(fromCoreGraphics: coreGraphicsRect), appKitRect)
    }

    func testDisplayResolverUsesCoreGraphicsPointForTargetDisplay() {
        let first = DisplayGeometry(
            identifier: 1,
            frame: .zero,
            visibleFrame: .zero,
            coreGraphicsBounds: CGRect(x: 0, y: 0, width: 1000, height: 800)
        )
        let second = DisplayGeometry(
            identifier: 2,
            frame: CGRect(x: 1000, y: 0, width: 1000, height: 800),
            visibleFrame: CGRect(x: 1000, y: 0, width: 1000, height: 800),
            coreGraphicsBounds: CGRect(x: 1000, y: 0, width: 1000, height: 800)
        )
        XCTAssertEqual(DisplayGeometryResolver.display(atCoreGraphicsPoint: CGPoint(x: 1200, y: 400), among: [first, second])?.identifier, 2)
        XCTAssertNil(DisplayGeometryResolver.display(atCoreGraphicsPoint: CGPoint(x: 2200, y: 400), among: [first, second]))
    }

    func testDragSessionDistinguishesClickFromShortDragAndRejectedDropReasons() {
        let candidate = makeCandidate(windowID: 9, processIdentifier: 90)
        var session = WindowDragSession(threshold: 8)
        session.begin(at: .zero, candidate: candidate)
        XCTAssertNil(session.finish(isDropTarget: true))

        session.begin(at: .zero, candidate: candidate)
        session.move(to: CGPoint(x: 3, y: 0))
        XCTAssertEqual(session.finish(isDropTarget: true), .dragTooShort)

        session.begin(at: .zero, candidate: candidate)
        session.move(to: CGPoint(x: 8, y: 0))
        XCTAssertEqual(session.finish(isDropTarget: false), .outsideDropTarget)
    }

    func testPinnedWindowAvailabilityIsNotPersisted() throws {
        var pinnedWindow = PinnedWindow(candidate: makeCandidate(windowID: 10, processIdentifier: 100))
        pinnedWindow.availability = .ownerTerminated
        let data = try JSONEncoder().encode(pinnedWindow)
        let encoded = try XCTUnwrap(String(data: data, encoding: .utf8))
        XCTAssertFalse(encoded.contains("availability"))
        XCTAssertEqual(try JSONDecoder().decode(PinnedWindow.self, from: data).availability, .available)
    }

    func testPinnedWindowLifecycleRemainsRecoverableWhenWindowIsAbsent() {
        XCTAssertEqual(
            PinnedWindowAvailabilityResolver.resolve(isProcessRunning: false, isWindowCurrent: false),
            .ownerTerminated
        )
        XCTAssertEqual(
            PinnedWindowAvailabilityResolver.resolve(isProcessRunning: true, isWindowCurrent: false),
            .windowUnavailable
        )
        XCTAssertEqual(
            PinnedWindowAvailabilityResolver.resolve(isProcessRunning: true, isWindowCurrent: true),
            .available
        )
    }

    func testWindowPinResolverRejectsDuplicateOrStaleIdentity() {
        let candidate = makeCandidate(windowID: 18, processIdentifier: 180)
        let pinned = PinnedWindow(candidate: candidate)

        XCTAssertEqual(WindowPinResultResolver.resolve(candidate, against: [pinned], isCurrent: true), .alreadyPinned)
        XCTAssertEqual(WindowPinResultResolver.resolve(candidate, against: [], isCurrent: false), .stale)
        XCTAssertEqual(WindowPinResultResolver.resolve(candidate, against: [], isCurrent: true), .pinned)
    }

    func testWindowPinResolverPinnedIdentityExcludesUnboundEntries() {
        let candidate = makeCandidate(windowID: 18, processIdentifier: 180)
        let bound = PinnedWindow(candidate: candidate)
        let unresolved = PersistedPinnedWindow(
            id: UUID(),
            bundleIdentifier: candidate.bundleIdentifier,
            displayLabel: "Saved",
            createdAt: .now
        )

        XCTAssertTrue(WindowPinResultResolver.isPinned(candidate, among: [bound]))
        XCTAssertFalse(WindowPinResultResolver.isPinned(candidate, among: [PinnedWindow(restored: unresolved)]))
        XCTAssertFalse(WindowPinResultResolver.isPinned(candidate, among: []))
    }

    func testPersistedDockStateContainsOnlySafeReattachmentMetadata() throws {
        let id = UUID()
        let item = PersistedPinnedWindow(
            id: id,
            bundleIdentifier: "com.example.editor",
            displayLabel: "Editor",
            createdAt: Date(timeIntervalSince1970: 100)
        )
        let data = try JSONEncoder().encode(PersistedDockState(items: [item]))
        let text = try XCTUnwrap(String(data: data, encoding: .utf8))

        XCTAssertTrue(text.contains("com.example.editor"))
        XCTAssertTrue(text.contains("Editor"))
        XCTAssertFalse(text.contains("windowID"))
        XCTAssertFalse(text.contains("processIdentifier"))
        XCTAssertFalse(text.contains("title"))
        XCTAssertFalse(text.contains("bounds"))
        XCTAssertEqual(try JSONDecoder().decode(PersistedDockState.self, from: data).schemaVersion, 1)
    }

    @MainActor
    func testDockStoreIsOptInMigratesLegacySafeFieldsAndClearsData() throws {
        let suiteName = "DockMiniTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = DockStore(defaults: defaults)
        XCTAssertFalse(store.isPersistenceEnabled)
        XCTAssertNil(defaults.data(forKey: "dockMini.pinnedDockState.v1"))

        let legacyWindow = PinnedWindow(candidate: makeCandidate(
            windowID: 1,
            processIdentifier: 2,
            bundleIdentifier: "com.example.legacy",
            title: "Private Window Name"
        ))
        defaults.set(try JSONEncoder().encode([legacyWindow]), forKey: "dockMini.pinnedWindows")
        store.enable(with: [])
        let items = store.items
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items[0].displayLabel, "legacy")
        XCTAssertNil(defaults.data(forKey: "dockMini.pinnedWindows"))
        let migratedData = try XCTUnwrap(defaults.data(forKey: "dockMini.pinnedDockState.v1"))
        let migratedText = try XCTUnwrap(String(data: migratedData, encoding: .utf8))
        XCTAssertFalse(migratedText.contains("Private Window Name"))
        XCTAssertFalse(migratedText.contains("title"))

        let relaunchedStore = DockStore(defaults: defaults)
        XCTAssertTrue(relaunchedStore.isPersistenceEnabled)
        let restoredItem = try XCTUnwrap(relaunchedStore.items.first)
        let restoredWindow = PinnedWindow(restored: restoredItem)
        XCTAssertNil(restoredWindow.runtimeWindowID)
        XCTAssertNil(restoredWindow.processIdentifier)
        XCTAssertNil(restoredWindow.title)
        XCTAssertEqual(restoredWindow.availability, .needsReattachment)

        store.disableAndClear()
        XCTAssertNil(defaults.data(forKey: "dockMini.pinnedDockState.v1"))
        XCTAssertFalse(defaults.bool(forKey: "dockMini.pinnedPersistenceEnabled"))
    }

    func testReattachmentIsRestrictedToExactBundleAndUniqueCurrentCandidate() {
        let saved = PersistedPinnedWindow(
            id: UUID(),
            bundleIdentifier: "com.example.editor",
            displayLabel: "Editor",
            createdAt: .now
        )
        let match = makeCandidate(windowID: 1, processIdentifier: 10, bundleIdentifier: "com.example.editor")
        let otherApp = makeCandidate(windowID: 2, processIdentifier: 10, bundleIdentifier: "com.example.other")

        XCTAssertEqual(WindowReattachmentResolver.candidates(for: saved, among: [match, otherApp]), [match])
        XCTAssertTrue(WindowReattachmentResolver.canReattach(match, to: saved, among: [match]))
        XCTAssertFalse(WindowReattachmentResolver.canReattach(match, to: saved, among: [match, match]))
        XCTAssertFalse(WindowReattachmentResolver.canReattach(otherApp, to: saved, among: [otherApp]))
    }

    func testDiagnosticsExcludeWindowTitlesAndAppIdentifiers() {
        let candidate = makeCandidate(windowID: 55, processIdentifier: 77, bundleIdentifier: "com.secret.company", title: "Confidential Project")
        let report = DiagnosticsReport.make(
            windows: [PinnedWindow(candidate: candidate)],
            operatingSystemVersion: "macOS Test",
            applicationVersion: "1.0"
        )

        XCTAssertTrue(report.text.contains("macOS Test"))
        XCTAssertTrue(report.text.contains("Pinned items: 1"))
        XCTAssertFalse(report.text.contains("Confidential Project"))
        XCTAssertFalse(report.text.contains("com.secret.company"))
    }

    func testDragStatusesProvideActionableFeedbackWithoutWindowContent() {
        XCTAssertTrue(DragMonitorStatus.windowAlreadyPinned.message.contains("already pinned"))
        XCTAssertTrue(DragMonitorStatus.outsideDropTarget.message.contains("inside Dock Mini"))
        XCTAssertFalse(DragMonitorStatus.windowNotPinned.message.contains("Test Window"))
    }

    private func makeCandidate(
        windowID: UInt32,
        processIdentifier: Int32,
        bundleIdentifier: String = "com.example.app",
        title: String = "Test Window",
        bounds: CGRect = CGRect(x: 10, y: 20, width: 300, height: 200)
    ) -> WindowCandidate {
        WindowCandidate(
            windowID: windowID,
            processIdentifier: processIdentifier,
            bundleIdentifier: bundleIdentifier,
            title: title,
            ownerName: "Test App",
            bounds: bounds
        )
    }
}
