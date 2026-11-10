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
    var onRegistrationChange: ((Bool) -> Void)?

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
        guard shortcut.isEnabled else {
            onRegistrationChange?(false)
            return
        }
        var registeredHotKey: EventHotKeyRef?
        let result = RegisterEventHotKey(
            shortcut.keyCode,
            modifiers(for: shortcut),
            hotKeyID,
            GetApplicationEventTarget(),
            OptionBits(kEventHotKeyExclusive),
            &registeredHotKey
        )
        guard result == noErr else {
            logger.error("Unable to register global hotkey: \(result, privacy: .public)")
            onRegistrationChange?(result == eventHotKeyExistsErr)
            return
        }
        hotKey = registeredHotKey
        onRegistrationChange?(false)
    }

    private func modifiers(for shortcut: PinShortcut) -> UInt32 {
        var carbonModifiers: UInt32 = 0
        if shortcut.modifiers & PinShortcut.commandModifier != 0 { carbonModifiers |= UInt32(cmdKey) }
        if shortcut.modifiers & PinShortcut.optionModifier != 0 { carbonModifiers |= UInt32(optionKey) }
        if shortcut.modifiers & PinShortcut.controlModifier != 0 { carbonModifiers |= UInt32(controlKey) }
        if shortcut.modifiers & PinShortcut.shiftModifier != 0 { carbonModifiers |= UInt32(shiftKey) }
        return carbonModifiers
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
