import XCTest
@testable import DockMini

final class ToastBackdropTests: XCTestCase {
    /// Liquid Glass exists from macOS 26. A system that offers it must use it, so the toast reads
    /// as a system surface instead of an imitation.
    func testGlassIsUsedWhenAvailable() {
        XCTAssertEqual(ToastBackdropPolicy.backdrop(isGlassAvailable: true), .glass)
    }

    /// Earlier systems have no glass, so they keep the visual effect view.
    func testVisualEffectIsUsedWithoutGlass() {
        XCTAssertEqual(ToastBackdropPolicy.backdrop(isGlassAvailable: false), .visualEffect)
    }

    /// The answer has to follow the running system rather than a fixed assumption.
    func testBackdropFollowsTheRunningSystem() {
        let isGlassAvailable = ProcessInfo.processInfo.isOperatingSystemAtLeast(
            OperatingSystemVersion(majorVersion: 26, minorVersion: 0, patchVersion: 0)
        )
        let expected: ToastBackdrop = isGlassAvailable ? .glass : .visualEffect
        XCTAssertEqual(ToastBackdropPolicy.backdrop(isGlassAvailable: isGlassAvailable), expected)
    }

    /// The glass draws its own edge. A system window shadow on top of it is a rectangle-shaped
    /// darkening around a pill, so it leaves a dark rim; the visual effect view keeps the shadow.
    func testOnlyTheVisualEffectTakesTheWindowShadow() {
        XCTAssertFalse(ToastBackdropPolicy.wantsPanelShadow(for: .glass))
        XCTAssertTrue(ToastBackdropPolicy.wantsPanelShadow(for: .visualEffect))
    }

    /// Every level tints the glass with its own colour, so the levels stay distinguishable when the
    /// tint is carried by the glass instead of a drawn capsule.
    func testEveryLevelTintsTheGlassWithItsOwnColour() {
        let colours = [ToastLevel.info, .success, .warning, .error].map { level -> String in
            guard let colour = level.tintNSColor.usingColorSpace(.sRGB) else { return "nil" }
            return "\(colour.redComponent),\(colour.greenComponent),\(colour.blueComponent)"
        }
        XCTAssertEqual(Set(colours).count, 4)
    }

    /// The glass tint carries the strength the level defines, so the glass keeps its refraction
    /// instead of being painted over.
    func testGlassTintUsesTheLevelStrength() {
        for level in [ToastLevel.info, .success, .warning, .error] {
            let alpha = level.tintNSColor.usingColorSpace(.sRGB)?.alphaComponent ?? -1
            XCTAssertEqual(alpha, level.tintOpacity, accuracy: 0.001)
        }
    }
}
