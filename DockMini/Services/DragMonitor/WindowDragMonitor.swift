import AppKit
import ApplicationServices
import CoreGraphics
import os

@MainActor
final class WindowDragMonitor: WindowDragMonitoring {
    private let logger = Logger(subsystem: "com.dockmini.app", category: "window-pinning")
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var onDrop: ((WindowCandidate, CGPoint) -> WindowPinResult)?
    private var onStatusChange: ((DragMonitorStatus) -> Void)?
    private var candidateAtPoint: ((CGPoint) -> WindowCandidate?)?
    private var isCurrent: ((WindowCandidate) -> Bool)?
    private var isDropTarget: ((CGPoint) -> Bool)?
    private var shouldIgnoreDragOrigin: ((CGPoint) -> Bool)?
    private var onDragLocation: ((CGPoint, WindowCandidate?) -> Void)?
    private var onDragEnded: (() -> Void)?
    private var dragSession = WindowDragSession()

    func start(
        candidateAtPoint: @escaping (CGPoint) -> WindowCandidate?,
        isCurrent: @escaping (WindowCandidate) -> Bool,
        isDropTarget: @escaping (CGPoint) -> Bool,
        shouldIgnoreDragOrigin: @escaping (CGPoint) -> Bool,
        onDragLocation: @escaping (CGPoint, WindowCandidate?) -> Void,
        onDragEnded: @escaping () -> Void,
        onDrop: @escaping (WindowCandidate, CGPoint) -> WindowPinResult,
        onStatusChange: @escaping (DragMonitorStatus) -> Void
    ) -> Bool {
        stop()
        self.candidateAtPoint = candidateAtPoint
        self.isCurrent = isCurrent
        self.isDropTarget = isDropTarget
        self.shouldIgnoreDragOrigin = shouldIgnoreDragOrigin
        self.onDragLocation = onDragLocation
        self.onDragEnded = onDragEnded
        self.onDrop = onDrop
        self.onStatusChange = onStatusChange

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

        let eventMask = (1 << CGEventType.leftMouseDown.rawValue) |
            (1 << CGEventType.leftMouseDragged.rawValue) |
            (1 << CGEventType.leftMouseUp.rawValue) |
            (1 << CGEventType.tapDisabledByTimeout.rawValue) |
            (1 << CGEventType.tapDisabledByUserInput.rawValue)
        guard let eventTap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: CGEventMask(eventMask),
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

    func stop() {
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
        isCurrent = nil
        isDropTarget = nil
        shouldIgnoreDragOrigin = nil
        onDragLocation = nil
        onDragEnded = nil
        dragSession.reset()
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

    private func handle(type: CGEventType, location: CGPoint) {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            dragSession.reset()
            onDragEnded?()
            handleDisabledTap()
            return
        }

        switch type {
        case .leftMouseDown:
            guard shouldIgnoreDragOrigin?(location) != true else {
                dragSession.reset()
                logger.debug("Ignored drag originating inside the Dock Mini panel")
                return
            }
            onStatusChange?(.listening)
            dragSession.begin(at: location, candidate: candidateAtPoint?(location))
        case .leftMouseDragged:
            dragSession.move(to: location)
            if dragSession.hasCrossedThreshold {
                onDragLocation?(location, dragSession.origin)
            }
        case .leftMouseUp:
            if dragSession.hasCrossedThreshold {
                onDragLocation?(location, dragSession.origin)
            }
            let isDropTarget = isDropTarget?(location) == true
            let result = dragSession.finish(
                isDropTarget: isDropTarget,
                originIsCurrent: isDropTarget && (dragSession.origin.map { isCurrent?($0) == true } ?? false)
            )
            switch result {
            case let .accepted(candidate):
                switch onDrop?(candidate, location) {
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
            case .noEligibleOrigin:
                logger.notice("Rejected drop without an eligible window origin")
                onStatusChange?(.windowNotPinned)
            case .staleOrigin:
                logger.notice("Rejected drop because the origin window is stale")
                onStatusChange?(.windowNoLongerAvailable)
            case .outsideDropTarget:
                logger.notice("Rejected drop outside Dock Mini")
                onStatusChange?(.outsideDropTarget)
            case .dragTooShort:
                logger.notice("Ignored drag below the minimum movement threshold")
            case nil:
                break
            }
            onDragEnded?()
        default:
            break
        }
    }
}
