import Carbon.HIToolbox
import Foundation

/// What happened to the registration of the global pin shortcut.
enum GlobalHotKeyRegistrationState: Equatable, Sendable {
    /// The shortcut is registered, so pressing it reaches Dock Mini.
    case registered
    /// No shortcut is configured, so nothing is registered.
    case disabled
    /// Another application already owns the shortcut.
    case conflict
    /// The shortcut could not be registered for another reason, so pressing it does nothing.
    case failed
}

enum GlobalHotKeyRegistrationPolicy {
    static func state(isEnabled: Bool, status: OSStatus) -> GlobalHotKeyRegistrationState {
        guard isEnabled else { return .disabled }
        if status == noErr { return .registered }
        return status == OSStatus(eventHotKeyExistsErr) ? .conflict : .failed
    }
}
