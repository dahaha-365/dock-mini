import Foundation

/// Converts and delivers preview frames, converting only the frame that is actually delivered.
///
/// A live preview can produce frames faster than the consumer drains them. Newer frames replace the
/// pending one, and a frame that is replaced is never converted: converting a frame costs a full
/// render, so a busy consumer costs one conversion per delivered frame instead of one per frame.
final class CoalescingFrameDelivery<Source, Delivered> {
    private let buffer = LatestFrameBuffer<Source>()
    private let queue: DispatchQueue
    private let transform: (Source) -> Delivered?
    private let deliver: (Delivered) -> Void

    init(
        queue: DispatchQueue,
        transform: @escaping (Source) -> Delivered?,
        deliver: @escaping (Delivered) -> Void
    ) {
        self.queue = queue
        self.transform = transform
        self.deliver = deliver
    }

    /// Offers one frame. The first frame of a delivery cycle schedules the conversion of whichever
    /// frame is newest when that cycle runs.
    func offer(_ source: Source) {
        guard buffer.offer(source) else { return }
        queue.async { [buffer, transform, deliver] in
            guard let latest = buffer.takeLatest(), let delivered = transform(latest) else { return }
            deliver(delivered)
        }
    }
}
