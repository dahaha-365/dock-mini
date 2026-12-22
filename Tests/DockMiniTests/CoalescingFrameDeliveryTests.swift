import XCTest
@testable import DockMini

private final class Recorder<Value>: @unchecked Sendable {
    private let lock = NSLock()
    private var values: [Value] = []

    func append(_ value: Value) {
        lock.lock()
        values.append(value)
        lock.unlock()
    }

    var snapshot: [Value] {
        lock.lock()
        defer { lock.unlock() }
        return values
    }
}

final class CoalescingFrameDeliveryTests: XCTestCase {
    private func waitUntil(
        _ condition: () -> Bool,
        timeout: TimeInterval = 2,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return }
            usleep(2_000)
        }
        XCTFail("Timed out waiting for the frame delivery", file: file, line: line)
    }

    /// While the consumer is busy, newer frames replace the pending one. Only the frame that is
    /// actually delivered may be converted: converting every frame costs a full render per frame.
    func testOnlyTheDeliveredFrameIsConverted() {
        let queue = DispatchQueue(label: "test.coalescing.busy")
        let gate = DispatchSemaphore(value: 0)
        queue.async { gate.wait() }
        let converted = Recorder<Int>()
        let delivered = Recorder<Int>()
        let delivery = CoalescingFrameDelivery<Int, Int>(
            queue: queue,
            transform: { value in
                converted.append(value)
                return value
            },
            deliver: { delivered.append($0) }
        )

        delivery.offer(1)
        delivery.offer(2)
        delivery.offer(3)
        gate.signal()
        waitUntil { delivered.snapshot.count == 1 }

        XCTAssertEqual(converted.snapshot, [3])
        XCTAssertEqual(delivered.snapshot, [3])
    }

    func testFramesAreDeliveredAgainAfterTheConsumerDrainedTheBuffer() {
        let queue = DispatchQueue(label: "test.coalescing.idle")
        let delivered = Recorder<Int>()
        let delivery = CoalescingFrameDelivery<Int, Int>(
            queue: queue,
            transform: { $0 },
            deliver: { delivered.append($0) }
        )

        delivery.offer(1)
        waitUntil { delivered.snapshot == [1] }
        delivery.offer(2)
        waitUntil { delivered.snapshot == [1, 2] }

        XCTAssertEqual(delivered.snapshot, [1, 2])
    }

    func testAFrameThatCannotBeConvertedIsNotDelivered() {
        let queue = DispatchQueue(label: "test.coalescing.unconvertible")
        let delivered = Recorder<Int>()
        let delivery = CoalescingFrameDelivery<Int, Int>(
            queue: queue,
            transform: { $0 == 1 ? nil : $0 },
            deliver: { delivered.append($0) }
        )

        delivery.offer(1)
        delivery.offer(2)
        waitUntil { delivered.snapshot == [2] }

        XCTAssertEqual(delivered.snapshot, [2])
    }
}
