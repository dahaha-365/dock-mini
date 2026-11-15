import Foundation

/// Keeps at most one undelivered value; newer frames replace stale frames while the consumer is busy.
final class LatestFrameBuffer<Value> {
    private let lock = NSLock()
    private var latestValue: Value?
    private var hasPendingValue = false
    private var deliveryScheduled = false

    /// Returns true only when the caller needs to schedule a consumer delivery.
    func offer(_ value: Value) -> Bool {
        lock.lock()
        latestValue = value
        hasPendingValue = true
        let shouldScheduleDelivery = !deliveryScheduled
        deliveryScheduled = true
        lock.unlock()
        return shouldScheduleDelivery
    }

    func takeLatest() -> Value? {
        lock.lock()
        defer { lock.unlock() }
        guard hasPendingValue else { return nil }

        let value = latestValue
        latestValue = nil
        hasPendingValue = false
        deliveryScheduled = false
        return value
    }
}
