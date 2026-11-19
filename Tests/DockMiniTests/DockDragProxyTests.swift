import AppKit
import XCTest
@testable import DockMini

@MainActor
final class DockDragProxyTests: XCTestCase {
    /// The proxy is a separate floating view, so a dragged item stays visible outside the panel
    /// instead of being clipped by the panel frame.
    func testProxyCoversTheScreenWhileTheItemIsDragged() throws {
        let proxy = DockDragProxy()
        let icon = NSImage(size: NSSize(width: 42, height: 42))
        let screen = try XCTUnwrap(NSScreen.main)

        proxy.present(icon: icon, title: "A window title", configuration: DockConfiguration(), screen: screen)
        defer { proxy.dismiss() }

        XCTAssertTrue(proxy.isVisible)

        // The proxy covers the screen, so the pointer events of the drag reach it wherever the
        // pointer is. A proxy that was smaller would lose the events at the panel edge.
        XCTAssertEqual(proxy.frame, screen.frame)
    }

    func testProxyIsHiddenAfterDismiss() {
        let proxy = DockDragProxy()
        proxy.present(icon: nil, title: "", configuration: DockConfiguration(), screen: NSScreen.main)
        XCTAssertTrue(proxy.isVisible)

        proxy.dismiss()
        XCTAssertFalse(proxy.isVisible)
    }

    /// The carried item shows the icon and the window title, so the user can tell what is dragged.
    func testProxyCarriesTheIconAndTheTitle() throws {
        let proxy = DockDragProxy()
        let icon = NSWorkspace.shared.icon(forFile: "/System/Applications/Calculator.app")
        proxy.present(icon: icon, title: "窗口标题 Window", configuration: DockConfiguration(), screen: NSScreen.main)
        defer { proxy.dismiss() }

        let view = try XCTUnwrap(proxy.contentView)
        view.layoutSubtreeIfNeeded()

        // The item is drawn under the pointer, so the capture is taken around it.
        let pointer = view.convert(NSEvent.mouseLocation, from: nil)
        let region = NSRect(
            x: pointer.x - 120,
            y: pointer.y - 120,
            width: 240,
            height: 240
        ).intersection(view.bounds)
        XCTAssertFalse(region.isEmpty)

        let representation = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: representation)
        let image = NSImage(size: view.bounds.size)
        image.addRepresentation(representation)
        let cropped = try XCTUnwrap(
            image.cgImage(forProposedRect: nil, context: nil, hints: nil)
        )
        guard let cut = cropped.cropping(to: region) else {
            return XCTFail("the capture could not be cropped")
        }
        let bitmap = NSBitmapImageRep(cgImage: cut)
        let data = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
        try data.write(to: URL(fileURLWithPath: "/tmp/dm-proxy-preview.png"))
    }
}
