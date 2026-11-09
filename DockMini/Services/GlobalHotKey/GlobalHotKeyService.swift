import AppKit
import Carbon.HIToolbox
import os

@MainActor
final class GlobalHotKeyService {
    private let logger = Logger(subsystem: "com.dockmini.app", category: "global-hotkey")
    private let hotKeyID = EventHotKeyID(signature: OSType(0x444D4E49), id: 1)
    private var hotKey: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?
    var onPress: (() -> Void)?

    init() {
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let result = InstallEventHandler(
            GetApplicationEventTarget(),
            Self.handleEvent,
            1,
            &eventType,
            Unmanaged.passUnretained(self).toOpaque(),
            &eventHandler
        )
        if result != noErr {
            logger.error("Unable to install global hotkey event handler: \(result, privacy: .public)")
        }
    }

    func update(shortcut: PinShortcut) {
        if let hotKey {
            UnregisterEventHotKey(hotKey)
            self.hotKey = nil
        }
        guard shortcut != .disabled else { return }
        var registeredHotKey: EventHotKeyRef?
        let result = RegisterEventHotKey(
            UInt32(kVK_ANSI_P),
            modifiers(for: shortcut),
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &registeredHotKey
        )
        guard result == noErr else {
            logger.error("Unable to register global hotkey: \(result, privacy: .public)")
            return
        }
        hotKey = registeredHotKey
    }

    private func modifiers(for shortcut: PinShortcut) -> UInt32 {
        switch shortcut {
        case .commandOptionP: UInt32(cmdKey | optionKey)
        case .commandShiftP: UInt32(cmdKey | shiftKey)
        case .controlOptionP: UInt32(controlKey | optionKey)
        case .disabled: 0
        }
    }

    deinit {
        if let hotKey { UnregisterEventHotKey(hotKey) }
        if let eventHandler { RemoveEventHandler(eventHandler) }
    }

    private static let handleEvent: EventHandlerUPP = { _, event, userData in
        guard let event, let userData else { return noErr }
        var pressedID = EventHotKeyID()
        let result = GetEventParameter(
            event,
            EventParamName(kEventParamDirectObject),
            EventParamType(typeEventHotKeyID),
            nil,
            MemoryLayout<EventHotKeyID>.size,
            nil,
            &pressedID
        )
        guard result == noErr else { return result }
        let service = Unmanaged<GlobalHotKeyService>.fromOpaque(userData).takeUnretainedValue()
        guard pressedID.signature == service.hotKeyID.signature,
              pressedID.id == service.hotKeyID.id
        else { return noErr }
        Task { @MainActor [weak service] in service?.onPress?() }
        return noErr
    }
}
