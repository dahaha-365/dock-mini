import Foundation
import CoreImage
import CoreMedia
import CoreVideo
import ScreenCaptureKit

@MainActor
final class WindowCaptureService: WindowCapturing {
    private var stream: SCStream?
    private var output: WindowPreviewStreamOutput?
    private var activeWindowID: UUID?
    private var generation: UInt64 = 0

    func captureStill(for window: PinnedWindow) async throws -> CGImage {
        guard #available(macOS 14.0, *),
              let processIdentifier = window.processIdentifier,
              let windowID = window.runtimeWindowID
        else { throw WindowServiceError.missingRuntimeIdentity }

        let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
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
        let filter = SCContentFilter(desktopIndependentWindow: target)
        let configuration = SCStreamConfiguration()
        let captureSize = WindowCaptureResolution.size(for: target.frame)
        configuration.width = Int(captureSize.width)
        configuration.height = Int(captureSize.height)
        configuration.showsCursor = false

        return try await withCheckedThrowingContinuation { continuation in
            SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration) { image, error in
                if let image {
                    continuation.resume(returning: image)
                } else {
                    continuation.resume(throwing: error ?? WindowServiceError.windowNoLongerAvailable)
                }
            }
        }
    }

    func startPreview(
        for window: PinnedWindow,
        onFrame: @escaping (CGImage?) -> Void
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
                throw WindowServiceError.windowNoLongerAvailable
            }
            let shareableWindow = content.windows[targetIndex]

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
                        onFrame(image)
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
                        onFrame(nil)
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
    let queue = DispatchQueue(label: "com.dockmini.preview.frames", qos: .userInitiated)
    private let context = CIContext(options: [.cacheIntermediates: false])
    private let latestFrameBuffer = LatestFrameBuffer<CGImage>()
    private let onFrame: (CGImage?) -> Void
    private let onStreamFailure: () -> Void

    init(onFrame: @escaping (CGImage?) -> Void, onStreamFailure: @escaping () -> Void) {
        self.onFrame = onFrame
        self.onStreamFailure = onStreamFailure
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen,
              CMSampleBufferIsValid(sampleBuffer),
              let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer)
        else { return }
        guard let image = context.createCGImage(CIImage(cvPixelBuffer: pixelBuffer), from: CGRect(
            x: 0,
            y: 0,
            width: CVPixelBufferGetWidth(pixelBuffer),
            height: CVPixelBufferGetHeight(pixelBuffer)
        )) else { return }
        guard latestFrameBuffer.offer(image) else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self, let latestFrame = self.latestFrameBuffer.takeLatest() else { return }
            self.onFrame(latestFrame)
        }
    }

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        onStreamFailure()
    }
}
