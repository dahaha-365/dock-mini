import Foundation
import CoreImage
import CoreMedia
import CoreVideo
import ScreenCaptureKit

@MainActor
final class WindowCaptureService: WindowCapturing {
    /// Reads the Accessibility frames that tell a Stage Manager thumbnail apart from its window.
    private let accessibilityWindows: AccessibilityWindowReading
    private var stream: SCStream?
    private var output: WindowPreviewStreamOutput?
    private var activeWindowID: UUID?
    private var generation: UInt64 = 0

    init(accessibilityWindows: AccessibilityWindowReading? = nil) {
        self.accessibilityWindows = accessibilityWindows ?? AccessibilityWindowReader()
    }

    func captureStill(for window: PinnedWindow) async throws -> CGImage {
        guard #available(macOS 14.0, *),
              let processIdentifier = window.processIdentifier,
              let windowID = window.runtimeWindowID
        else { throw WindowServiceError.missingRuntimeIdentity }

        // The full shareable content is used: a window that is not on screen, such as an inactive
        // tab of a tabbed application, can still be captured as a still.
        let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: false)
        let identities = content.windows.map {
            WindowCaptureIdentity(
                windowID: $0.windowID,
                processIdentifier: Int32($0.owningApplication?.processID ?? -1)
            )
        }
        guard let index = WindowCaptureTargetResolver.uniqueIndex(
            for: WindowCaptureIdentity(windowID: windowID, processIdentifier: processIdentifier),
            among: identities
        ), content.windows[index].windowLayer == 0 else {
            throw WindowServiceError.windowNoLongerAvailable
        }

        let target = content.windows[index]
        // A window Stage Manager presents as a strip thumbnail is reported as on screen at the
        // thumbnail's frame; capturing it would return the skewed thumbnail instead of the window.
        if target.isOnScreen,
           await isStageManagerThumbnail(window: window, frame: target.frame) {
            throw WindowServiceError.windowNotVisible
        }
        let filter = SCContentFilter(desktopIndependentWindow: target)
        let configuration = SCStreamConfiguration()
        let captureSize = WindowCaptureResolution.size(for: target.frame)
        configuration.width = Int(captureSize.width)
        configuration.height = Int(captureSize.height)
        configuration.showsCursor = false
        let isOnScreen = target.isOnScreen

        return try await withCheckedThrowingContinuation { continuation in
            SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration) { image, error in
                if let image {
                    continuation.resume(returning: image)
                } else if !isOnScreen {
                    // The window is in the session but not on screen, and the window server keeps no
                    // content for it right now, for example a window parked in another Stage Manager
                    // stage.
                    continuation.resume(throwing: WindowServiceError.windowNotVisible)
                } else {
                    continuation.resume(throwing: error ?? WindowServiceError.windowNoLongerAvailable)
                }
            }
        }
    }

    func startPreview(
        for window: PinnedWindow,
        onFrame: @escaping (CGImage?, WindowServiceError?) -> Void
    ) async throws {
        if activeWindowID == window.id, stream != nil { return }
        await stopPreview()
        generation &+= 1
        let currentGeneration = generation
        activeWindowID = window.id

        guard let processIdentifier = window.processIdentifier,
              let windowID = window.runtimeWindowID
        else {
            activeWindowID = nil
            throw WindowServiceError.missingRuntimeIdentity
        }

        do {
            let content = try await SCShareableContent.excludingDesktopWindows(
                true,
                onScreenWindowsOnly: true
            )
            guard generation == currentGeneration else { return }
            let identities = content.windows.map { shareableWindow in
                WindowCaptureIdentity(
                    windowID: shareableWindow.windowID,
                    processIdentifier: Int32(shareableWindow.owningApplication?.processID ?? -1)
                )
            }
            guard let targetIndex = WindowCaptureTargetResolver.uniqueIndex(
                for: WindowCaptureIdentity(windowID: windowID, processIdentifier: processIdentifier),
                among: identities
            ), content.windows[targetIndex].windowLayer == 0 else {
                activeWindowID = nil
                // The window may exist but be off screen, for example an inactive tab of a tabbed
                // application. Such a window produces no frames, so the preview would never load.
                if await windowExists(butIsOffScreen: windowID, processIdentifier: processIdentifier) {
                    throw WindowServiceError.windowNotVisible
                }
                throw WindowServiceError.windowNoLongerAvailable
            }
            let shareableWindow = content.windows[targetIndex]
            let isThumbnail = shareableWindow.isOnScreen
                ? await isStageManagerThumbnail(window: window, frame: shareableWindow.frame)
                : false
            guard generation == currentGeneration else { return }
            if isThumbnail {
                // The window is on screen only as a Stage Manager thumbnail. Streaming it would show
                // the thumbnail; it has no window content to stream right now.
                activeWindowID = nil
                throw WindowServiceError.windowNotVisible
            }

            let filter = SCContentFilter(desktopIndependentWindow: shareableWindow)
            let configuration = SCStreamConfiguration()
            let captureSize = WindowCaptureResolution.size(for: shareableWindow.frame)
            configuration.width = Int(captureSize.width)
            configuration.height = Int(captureSize.height)
            configuration.minimumFrameInterval = CMTime(value: 1, timescale: 6)
            configuration.queueDepth = 2
            configuration.showsCursor = false

            let output = WindowPreviewStreamOutput(
                onFrame: { [weak self] image in
                    DispatchQueue.main.async { [weak self] in
                        guard let self,
                              self.generation == currentGeneration,
                              self.activeWindowID == window.id
                        else { return }
                        onFrame(image, nil)
                    }
                },
                onStreamFailure: { [weak self] in
                    DispatchQueue.main.async { [weak self] in
                        guard let self,
                              self.generation == currentGeneration,
                              self.activeWindowID == window.id
                        else { return }
                        self.activeWindowID = nil
                        self.stream = nil
                        self.output = nil
                        onFrame(nil, .windowNoLongerAvailable)
                    }
                }
            )
            let stream = SCStream(filter: filter, configuration: configuration, delegate: output)
            try stream.addStreamOutput(output, type: .screen, sampleHandlerQueue: output.queue)
            self.output = output
            self.stream = stream
            try await stream.startCapture()
        } catch {
            if generation == currentGeneration {
                await stopPreview()
            }
            throw error
        }
    }

    /// Whether Stage Manager currently presents the window as a strip thumbnail.
    private func isStageManagerThumbnail(window: PinnedWindow, frame: CGRect) async -> Bool {
        guard let processIdentifier = window.processIdentifier else { return false }
        let windows = await accessibilityWindows.standardWindows(ofProcessIdentifier: processIdentifier)
        return StageManagerPresentationResolver.isThumbnail(
            windowFrame: frame,
            windowTitle: window.title,
            accessibilityWindows: windows
        )
    }

    /// Whether the window is still known to the session but is not on screen.
    private func windowExists(butIsOffScreen windowID: UInt32, processIdentifier: Int32) async -> Bool {
        guard let content = try? await SCShareableContent.excludingDesktopWindows(
            true,
            onScreenWindowsOnly: false
        ) else { return false }
        return content.windows.contains { shareableWindow in
            shareableWindow.windowID == windowID
                && Int32(shareableWindow.owningApplication?.processID ?? -1) == processIdentifier
        }
    }

    deinit {
        // A stream that is still running would keep delivering frames to an output whose owner is
        // gone. An explicit stopPreview() is still the owner's contract; this is a backstop.
        stream?.stopCapture { _ in }
    }

    func stopPreview() async {
        generation &+= 1
        activeWindowID = nil
        let stream = self.stream
        self.stream = nil
        output = nil
        if let stream {
            try? await stream.stopCapture()
        }
    }
}

private final class WindowPreviewStreamOutput: NSObject, SCStreamOutput, SCStreamDelegate {
    let queue: DispatchQueue
    /// CIContext creation is expensive; Apple's guidance is to create one and reuse it. A per-session
    /// context kept Metal/IOAccelerator allocations alive between preview hovers, so all outputs share one.
    private static let frameContext = CIContext(options: [.cacheIntermediates: false])
    /// Frames are coalesced before they are converted: a frame that a newer frame replaces while the
    /// consumer is busy is never rendered into an image.
    private let delivery: CoalescingFrameDelivery<CVPixelBuffer, CGImage>
    private let onStreamFailure: () -> Void

    init(onFrame: @escaping (CGImage?) -> Void, onStreamFailure: @escaping () -> Void) {
        let queue = DispatchQueue(label: "com.dockmini.preview.frames", qos: .userInitiated)
        self.queue = queue
        self.onStreamFailure = onStreamFailure
        self.delivery = CoalescingFrameDelivery(
            queue: queue,
            transform: { pixelBuffer in
                Self.frameContext.createCGImage(CIImage(cvPixelBuffer: pixelBuffer), from: CGRect(
                    x: 0,
                    y: 0,
                    width: CVPixelBufferGetWidth(pixelBuffer),
                    height: CVPixelBufferGetHeight(pixelBuffer)
                ))
            },
            deliver: { image in
                DispatchQueue.main.async { onFrame(image) }
            }
        )
        super.init()
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen,
              CMSampleBufferIsValid(sampleBuffer),
              let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer)
        else { return }
        delivery.offer(pixelBuffer)
    }

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        onStreamFailure()
    }
}
