import XCTest
@testable import DockMini

final class LatestFrameBufferTests: XCTestCase {
    func testOffersCoalesceUntilTheConsumerDrainsTheBuffer() {
        let buffer = LatestFrameBuffer<Int>()

        XCTAssertTrue(buffer.offer(1))
        XCTAssertFalse(buffer.offer(2))
        XCTAssertFalse(buffer.offer(3))
        XCTAssertEqual(buffer.takeLatest(), 3)
        XCTAssertNil(buffer.takeLatest())

        XCTAssertTrue(buffer.offer(4))
        XCTAssertEqual(buffer.takeLatest(), 4)
    }
}
