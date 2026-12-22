import AppKit
import ApplicationServices
import CoreGraphics
import os

@MainActor
final class WindowDragMonitor: WindowDragMonitoring {
    private let logger = Logger(subsystem: "com.dockmini.app", category: "window-pinning")
    /// The pointer events the session tap listens to.
    ///
    /// The two tap-disabled events are not part of the mask: their raw values lie far beyond the
    /// mask's width, so shifting by them yields zero and they could never be expressed here. macOS
    /// delivers them to the callback anyway, which is what `handle(type:location:)` recovers from.
    static let sessionEventMask: CGEventMask = CGEventMask(
        (1 << CGEventType.leftMouseDown.rawValue)
            | (1 << CGEventType.leftMouseDragged.rawValue)
            | (1 << CGEventType.leftMouseUp.rawValue)
    )
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var onDrop: ((WindowCandidate, CGPoint) async -> WindowPinResult)?
    private var onStatusChange: ((DragMonitorStatus) -> Void)?
    private var candidateAtPoint: ((CGPoint) async -> WindowCandidate?)?
    private var isDropTarget: ((CGPoint) -> Bool)?
    private var shouldIgnoreDragOrigin: ((CGPoint) -> Bool)?
    private var onDragLocation: ((CGPoint, WindowCandidate?) -> Void)?
    private var onDragEnded: (() -> Void)?
    private var dragSession = WindowDragSession()
    /// Resolves the window a running drag started on. It starts once the drag crosses the movement threshold.
    private var originTask: Task<WindowCandidate?, Never>?
    /// Identifies the gesture an asynchronous origin resolution belongs to.
    private var gestureGeneration: UInt64 = 0
    /// The newest pointer position of the running drag.
    private var lastDragLocation: CGPoint?

    func start(
        candidateAtPoint: @escaping (CGPoint) async -> WindowCandidate?,
        isDropTarget: @escaping (CGPoint) -> Bool,
        shouldIgnoreDragOrigin: @escaping (CGPoint) -> Bool,
        onDragLocation: @escaping (CGPoint, WindowCandidate?) -> Void,
        onDragEnded: @escaping () -> Void,
        onDrop: @escaping (WindowCandidate, CGPoint) async -> WindowPinResult,
        onStatusChange: @escaping (DragMonitorStatus) -> Void
    ) -> Bool {
        stop()
        configure(
            candidateAtPoint: candidateAtPoint,
            isDropTarget: isDropTarget,
            shouldIgnoreDragOrigin: shouldIgnoreDragOrigin,
            onDragLocation: onDragLocation,
            onDragEnded: onDragEnded,
            onDrop: onDrop,
            onStatusChange: onStatusChange
        )

        guard CGPreflightListenEventAccess() else {
            logger.notice("Input Monitoring preflight denied event monitoring")
            onStatusChange(.inputMonitoringRequired)
            return false
        }
        guard AXIsProcessTrusted() else {
            logger.notice("Accessibility preflight denied drag-origin validation")
            onStatusChange(.accessibilityDenied)
            return false
        }

        guard let eventTap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: Self.sessionEventMask,
            callback: Self.eventTapCallback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            logger.error("Failed to create the session event tap")
            onStatusChange(CGPreflightListenEventAccess() ? .eventTapUnavailable : .inputMonitoringRequired)
            return false
        }
        guard let runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, eventTap, 0) else {
            CGEvent.tapEnable(tap: eventTap, enable: false)
            onStatusChange(.eventTapUnavailable)
            return false
        }

        self.eventTap = eventTap
        self.runLoopSource = runLoopSource
        CFRunLoopAddSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        CGEvent.tapEnable(tap: eventTap, enable: true)
        onStatusChange(.listening)
        return true
    }

    /// Stores the gesture callbacks. It is separate from `start` so the gesture logic can be exercised
    /// without an event tap, which needs Input Monitoring authorization.
    func configure(
        candidateAtPoint: @escaping (CGPoint) async -> WindowCandidate?,
        isDropTarget: @escaping (CGPoint) -> Bool,
        shouldIgnoreDragOrigin: @escaping (CGPoint) -> Bool,
        onDragLocation: @escaping (CGPoint, WindowCandidate?) -> Void,
        onDragEnded: @escaping () -> Void,
        onDrop: @escaping (WindowCandidate, CGPoint) async -> WindowPinResult,
        onStatusChange: @escaping (DragMonitorStatus) -> Void
    ) {
        self.candidateAtPoint = candidateAtPoint
        self.isDropTarget = isDropTarget
        self.shouldIgnoreDragOrigin = shouldIgnoreDragOrigin
        self.onDragLocation = onDragLocation
        self.onDragEnded = onDragEnded
        self.onDrop = onDrop
        self.onStatusChange = onStatusChange
    }

    func stop() {
        cancelOriginResolution()
        if let eventTap {
            CGEvent.tapEnable(tap: eventTap, enable: false)
        }
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
        eventTap = nil
        runLoopSource = nil
        onDrop = nil
        onStatusChange = nil
        candidateAtPoint = nil
        isDropTarget = nil
        shouldIgnoreDragOrigin = nil
        onDragLocation = nil
        onDragEnded = nil
        dragSession.reset()
        lastDragLocation = nil
    }

    /// Recovers a tap that macOS disabled because of a timeout or forced user-input suspension.
    ///
    /// The allocated `CFMachPort` is re-enabled in place when Input Monitoring is still granted, so
    /// drag-to-pin keeps working without an app restart. If the permission was revoked while the app
    /// ran, re-enabling cannot succeed and the permission state is surfaced instead.
    private func handleDisabledTap() {
        guard let eventTap else {
            onStatusChange?(.eventTapUnavailable)
            return
        }
        switch EventTapRecoveryPolicy.decision(inputMonitoringAuthorized: CGPreflightListenEventAccess()) {
        case .reenable:
            CGEvent.tapEnable(tap: eventTap, enable: true)
            logger.notice("Session event tap was disabled by macOS and has been re-enabled")
            onStatusChange?(.listening)
        case .permissionRevoked:
            onStatusChange?(.inputMonitoringRequired)
        }
    }

    deinit {
        // The tap's userInfo holds an unretained pointer to this instance, so the run-loop source
        // must never outlive it. An explicit stop() is still the owner's contract; this is a backstop.
        if let eventTap {
            CGEvent.tapEnable(tap: eventTap, enable: false)
        }
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
    }

    private static let eventTapCallback: CGEventTapCallBack = { _, type, event, userInfo in
        guard let userInfo else { return Unmanaged.passUnretained(event) }
        let monitor = Unmanaged<WindowDragMonitor>.fromOpaque(userInfo).takeUnretainedValue()
        // The tap's run-loop source is added to the main run loop, so this callback already runs on
        // the main thread. Dispatching again through the main queue would re-queue every drag event
        // and, when the main thread is busy, delay servicing past the tap timeout that disables it.
        monitor.handle(type: type, location: event.location)
        return Unmanaged.passUnretained(event)
    }

    /// Handles one pointer event of the session. Nothing here enumerates windows or messages another
    /// process: the callback runs inside the event stream, where waiting for an application would stall
    /// the pointer and let macOS disable the tap.
    func handle(type: CGEventType, location: CGPoint) {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            cancelOriginResolution()
            gestureGeneration &+= 1
            dragSession.reset()
            lastDragLocation = nil
            onDragEnded?()
            handleDisabledTap()
            return
        }

        switch type {
        case .leftMouseDown:
            cancelOriginResolution()
            gestureGeneration &+= 1
            lastDragLocation = location
            guard shouldIgnoreDragOrigin?(location) != true else {
                dragSession.reset()
                logger.debug("Ignored drag originating inside the Dock Mini panel")
                return
            }
            onStatusChange?(.listening)
            // A press is not a window drag yet, so the window under the pointer stays unresolved.
            dragSession.begin(at: location)
        case .leftMouseDragged:
            lastDragLocation = location
            dragSession.move(to: location)
            guard dragSession.hasCrossedThreshold else { return }
            if dragSession.needsOriginResolution {
                dragSession.markOriginRequested()
                beginOriginResolution()
            }
            onDragLocation?(location, dragSession.origin)
        case .leftMouseUp:
            finishDrag(at: location)
        default:
            break
        }
    }

    /// Resolves the window the gesture started on, outside the event-tap callback.
    private func beginOriginResolution() {
        guard let candidateAtPoint else { return }
        let generation = gestureGeneration
        originTask = Task { @MainActor [weak self] in
            guard let self else { return nil }
            // A dragged window follows the pointer, so the newest pointer position is the one that still
            // lies inside the window the gesture started on.
            let candidate = await candidateAtPoint(self.lastDragLocation ?? .zero)
            guard self.gestureGeneration == generation else { return candidate }
            self.originTask = nil
            self.dragSession.setOrigin(candidate)
            return candidate
        }
    }

    private func cancelOriginResolution() {
        originTask?.cancel()
        originTask = nil
    }

    /// Ends the gesture. A drop that reached the dock is completed in a task, because resolving the
    /// origin and validating it against the session both message other processes.
    private func finishDrag(at location: CGPoint) {
        let crossedThreshold = dragSession.hasCrossedThreshold
        if crossedThreshold {
            onDragLocation?(location, dragSession.origin)
        }
        let isDropTarget = isDropTarget?(location) == true
        var session = dragSession
        let pendingOrigin = crossedThreshold ? originTask : nil
        originTask = nil
        gestureGeneration &+= 1
        lastDragLocation = nil
        dragSession.reset()

        guard crossedThreshold else {
            // A click or a too-short drag never resolved a window, so it ends without touching the window list.
            reportRejection(session.finish(isDropTarget: isDropTarget))
            return
        }

        Task { @MainActor [weak self] in
            if let pendingOrigin {
                session.setOrigin(await pendingOrigin.value)
            }
            guard let self else { return }
            let result = session.finish(isDropTarget: isDropTarget)
            guard case let .accepted(candidate) = result else {
                self.reportRejection(result)
                return
            }
            await self.completeDrop(of: candidate, at: location)
        }
    }

    /// Hands a drop to the owner, which pins the window when its runtime identity is still current.
    private func completeDrop(of candidate: WindowCandidate, at location: CGPoint) async {
        switch await onDrop?(candidate, location) {
        case .pinned:
            logger.debug("Accepted validated window drop")
            onStatusChange?(.listening)
        case .alreadyPinned:
            logger.notice("Rejected duplicate pinned-window drop")
            onStatusChange?(.windowAlreadyPinned)
        case .stale, .none:
            logger.notice("Rejected drop because the window identity is stale")
            onStatusChange?(.windowNoLongerAvailable)
        }
        onDragEnded?()
    }

    /// Ends a gesture that did not result in a drop.
    private func reportRejection(_ result: WindowDragSession.FinishResult?) {
        switch result {
        case .noEligibleOrigin:
            logger.notice("Rejected drop without an eligible window origin")
            onStatusChange?(.windowNotPinned)
        case .outsideDropTarget:
            logger.notice("Rejected drop outside Dock Mini")
            onStatusChange?(.outsideDropTarget)
        case .dragTooShort:
            logger.notice("Ignored drag below the minimum movement threshold")
        case .accepted, .none:
            break
        }
        onDragEnded?()
    }
}
