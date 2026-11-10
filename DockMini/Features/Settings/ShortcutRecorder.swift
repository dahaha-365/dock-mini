import AppKit
import Carbon.HIToolbox
import SwiftUI

struct ShortcutRecorder: NSViewRepresentable {
    @Binding var isRecording: Bool
    let onShortcutRecorded: (PinShortcut) -> Void

    func makeNSView(context: Context) -> ShortcutRecorderView {
        let view = ShortcutRecorderView()
        view.onShortcutRecorded = onShortcutRecorded
        view.onRecordingFinished = { isRecording = false }
        return view
    }

    func updateNSView(_ view: ShortcutRecorderView, context: Context) {
        view.onShortcutRecorded = onShortcutRecorded
        view.onRecordingFinished = { isRecording = false }
        view.isRecording = isRecording
    }
}

@MainActor
final class ShortcutRecorderView: NSView {
    var onShortcutRecorded: ((PinShortcut) -> Void)?
    var onRecordingFinished: (() -> Void)?
    var isRecording = false {
        didSet {
            guard isRecording != oldValue else { return }
            if isRecording {
                DispatchQueue.main.async { [weak self] in
                    guard let self, self.isRecording else { return }
                    self.window?.makeFirstResponder(self)
                }
            } else if window?.firstResponder === self {
                window?.makeFirstResponder(nil)
            }
        }
    }

    override var acceptsFirstResponder: Bool { true }

    override func keyDown(with event: NSEvent) {
        guard isRecording else {
            super.keyDown(with: event)
            return
        }
        _ = record(event)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard isRecording else { return super.performKeyEquivalent(with: event) }
        return record(event)
    }

    private func record(_ event: NSEvent) -> Bool {
        if event.keyCode == UInt16(kVK_Escape) {
            isRecording = false
            onRecordingFinished?()
            return true
        }
        let modifiers = PinShortcut.modifierMask(from: event.modifierFlags)
        guard modifiers != 0,
              let keyLabel = Self.label(for: event),
              !keyLabel.isEmpty
        else { return false }
        onShortcutRecorded?(PinShortcut(
            keyCode: UInt32(event.keyCode),
            modifiers: modifiers,
            keyLabel: keyLabel
        ))
        isRecording = false
        onRecordingFinished?()
        return true
    }

    private static func label(for event: NSEvent) -> String? {
        if let characters = event.charactersIgnoringModifiers, !characters.isEmpty {
            return characters.uppercased()
        }
        let functionKeyLabels: [UInt16: String] = [
            UInt16(kVK_F1): "F1", UInt16(kVK_F2): "F2", UInt16(kVK_F3): "F3", UInt16(kVK_F4): "F4",
            UInt16(kVK_F5): "F5", UInt16(kVK_F6): "F6", UInt16(kVK_F7): "F7", UInt16(kVK_F8): "F8",
            UInt16(kVK_F9): "F9", UInt16(kVK_F10): "F10", UInt16(kVK_F11): "F11", UInt16(kVK_F12): "F12",
            UInt16(kVK_F13): "F13", UInt16(kVK_F14): "F14", UInt16(kVK_F15): "F15", UInt16(kVK_F16): "F16",
            UInt16(kVK_F17): "F17", UInt16(kVK_F18): "F18", UInt16(kVK_F19): "F19", UInt16(kVK_F20): "F20"
        ]
        return functionKeyLabels[event.keyCode]
    }
}
