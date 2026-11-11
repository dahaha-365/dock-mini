import AppKit
import Foundation

struct PinShortcut: Codable, Equatable, Hashable, Sendable {
    static let commandModifier: UInt8 = 1 << 0
    static let optionModifier: UInt8 = 1 << 1
    static let controlModifier: UInt8 = 1 << 2
    static let shiftModifier: UInt8 = 1 << 3
    static let defaultValue = PinShortcut(keyCode: 35, modifiers: commandModifier | controlModifier, keyLabel: "P")
    static let disabled = PinShortcut(keyCode: 0, modifiers: 0, keyLabel: "", isEnabled: false)

    let keyCode: UInt32
    let modifiers: UInt8
    let keyLabel: String
    let isEnabled: Bool

    static func modifierMask(from flags: NSEvent.ModifierFlags) -> UInt8 {
        var value: UInt8 = 0
        if flags.contains(.command) { value |= commandModifier }
        if flags.contains(.option) { value |= optionModifier }
        if flags.contains(.control) { value |= controlModifier }
        if flags.contains(.shift) { value |= shiftModifier }
        return value
    }

    init(keyCode: UInt32, modifiers: UInt8, keyLabel: String, isEnabled: Bool = true) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.keyLabel = keyLabel.uppercased()
        self.isEnabled = isEnabled && modifiers != 0 && !keyLabel.isEmpty
    }

    /// Native menu key equivalent for letter and digit keys; nil for keys AppKit cannot show this way.
    var menuKeyEquivalent: String? {
        guard isEnabled, keyLabel.count == 1, let character = keyLabel.lowercased().first,
              character.isLetter || character.isNumber
        else { return nil }
        return String(character)
    }

    var menuModifierFlags: NSEvent.ModifierFlags {
        guard isEnabled else { return [] }
        var flags: NSEvent.ModifierFlags = []
        if modifiers & Self.controlModifier != 0 { flags.insert(.control) }
        if modifiers & Self.optionModifier != 0 { flags.insert(.option) }
        if modifiers & Self.shiftModifier != 0 { flags.insert(.shift) }
        if modifiers & Self.commandModifier != 0 { flags.insert(.command) }
        return flags
    }

    var displayName: String {
        guard isEnabled else { return "" }
        var symbols = ""
        if modifiers & Self.controlModifier != 0 { symbols += "⌃" }
        if modifiers & Self.optionModifier != 0 { symbols += "⌥" }
        if modifiers & Self.shiftModifier != 0 { symbols += "⇧" }
        if modifiers & Self.commandModifier != 0 { symbols += "⌘" }
        return symbols + keyLabel
    }

    private enum CodingKeys: String, CodingKey {
        case keyCode, modifiers, keyLabel, isEnabled
    }

    init(from decoder: Decoder) throws {
        if let legacyValue = try? decoder.singleValueContainer().decode(String.self) {
            switch legacyValue {
            case "commandOptionP": self = PinShortcut(keyCode: 35, modifiers: Self.commandModifier | Self.optionModifier, keyLabel: "P")
            case "commandShiftP": self = PinShortcut(keyCode: 35, modifiers: Self.commandModifier | Self.shiftModifier, keyLabel: "P")
            case "controlOptionP": self = PinShortcut(keyCode: 35, modifiers: Self.controlModifier | Self.optionModifier, keyLabel: "P")
            case "disabled": self = .disabled
            default: self = .defaultValue
            }
            return
        }
        if let legacyValues = try? decoder.container(keyedBy: CodingKeys.self),
           let legacyName = try? legacyValues.decode(String.self, forKey: .keyLabel),
           legacyValues.contains(.keyCode) == false {
            switch legacyName {
            case "commandOptionP": self = PinShortcut(keyCode: 35, modifiers: Self.commandModifier | Self.optionModifier, keyLabel: "P")
            case "commandShiftP": self = PinShortcut(keyCode: 35, modifiers: Self.commandModifier | Self.shiftModifier, keyLabel: "P")
            case "controlOptionP": self = PinShortcut(keyCode: 35, modifiers: Self.controlModifier | Self.optionModifier, keyLabel: "P")
            case "disabled": self = .disabled
            default: self = .defaultValue
            }
            return
        }
        let values = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            keyCode: try values.decode(UInt32.self, forKey: .keyCode),
            modifiers: try values.decode(UInt8.self, forKey: .modifiers),
            keyLabel: try values.decode(String.self, forKey: .keyLabel),
            isEnabled: try values.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? true
        )
    }

    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(keyCode, forKey: .keyCode)
        try values.encode(modifiers, forKey: .modifiers)
        try values.encode(keyLabel, forKey: .keyLabel)
        try values.encode(isEnabled, forKey: .isEnabled)
    }
}
