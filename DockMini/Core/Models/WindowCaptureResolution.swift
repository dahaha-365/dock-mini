import CoreGraphics

/// Calculates ScreenCaptureKit output dimensions without changing the target window's aspect ratio or
/// asking ScreenCaptureKit to upscale a small source window (which can introduce padded blank regions).
enum WindowCaptureResolution {
    static let maximumSize = CGSize(width: 640, height: 480)

    static func size(for frame: CGRect, maximumSize: CGSize = maximumSize) -> CGSize {
        let ratio = max(frame.width / max(frame.height, 1), 0.05)
        let maxWidth = max(1, maximumSize.width)
        let maxHeight = max(1, maximumSize.height)

        let sourceWidth = max(1, frame.width)
        let sourceHeight = max(1, frame.height)
        let scale = min(1, maxWidth / sourceWidth, maxHeight / sourceHeight)
        return CGSize(
            width: max(1, (sourceWidth * scale).rounded()),
            height: max(1, (sourceHeight * scale).rounded())
        )
    }
}
