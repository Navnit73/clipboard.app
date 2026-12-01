import AppKit
import Carbon
import Foundation

public struct HotkeyModifiers: OptionSet, Codable, Hashable, Sendable {
    public let rawValue: UInt32
    public init(rawValue: UInt32) { self.rawValue = rawValue }

    public static let command = HotkeyModifiers(rawValue: 1 << 0)
    public static let shift   = HotkeyModifiers(rawValue: 1 << 1)
    public static let option  = HotkeyModifiers(rawValue: 1 << 2)
    public static let control = HotkeyModifiers(rawValue: 1 << 3)

    public var carbonFlags: UInt32 {
        var flags: UInt32 = 0
        if contains(.command) { flags |= UInt32(cmdKey) }
        if contains(.shift)   { flags |= UInt32(shiftKey) }
        if contains(.option)  { flags |= UInt32(optionKey) }
        if contains(.control) { flags |= UInt32(controlKey) }
        return flags
    }

    public var displaySymbols: String {
        var s = ""
        if contains(.control) { s += "⌃" }
        if contains(.option)  { s += "⌥" }
        if contains(.shift)   { s += "⇧" }
        if contains(.command) { s += "⌘" }
        return s
    }

    public static func from(eventFlags: NSEvent.ModifierFlags) -> HotkeyModifiers {
        var mods: HotkeyModifiers = []
        if eventFlags.contains(.command) { mods.insert(.command) }
        if eventFlags.contains(.shift)   { mods.insert(.shift) }
        if eventFlags.contains(.option)  { mods.insert(.option) }
        if eventFlags.contains(.control) { mods.insert(.control) }
        return mods
    }
}

public struct HotkeyCombo: Codable, Hashable, Sendable {
    public var keyCode: UInt32
    public var modifiers: HotkeyModifiers

    public init(keyCode: UInt32, modifiers: HotkeyModifiers) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    public static let defaultOpenPanel = HotkeyCombo(keyCode: UInt32(kVK_ANSI_V), modifiers: [.command, .shift])
    /// Unremovable Settings shortcut (Clipy lock-out protection).
    public static let lockedSettings = HotkeyCombo(keyCode: UInt32(kVK_ANSI_Comma), modifiers: [.command, .option])
    public static let defaultQueueNext = HotkeyCombo(keyCode: UInt32(kVK_ANSI_B), modifiers: [.command, .shift])

    public var displayString: String {
        modifiers.displaySymbols + Self.keyLabel(for: keyCode)
    }

    public static func keyLabel(for keyCode: UInt32) -> String {
        switch Int(keyCode) {
        case kVK_ANSI_A: "A"
        case kVK_ANSI_B: "B"
        case kVK_ANSI_C: "C"
        case kVK_ANSI_D: "D"
        case kVK_ANSI_E: "E"
        case kVK_ANSI_F: "F"
        case kVK_ANSI_G: "G"
        case kVK_ANSI_H: "H"
        case kVK_ANSI_I: "I"
        case kVK_ANSI_J: "J"
        case kVK_ANSI_K: "K"
        case kVK_ANSI_L: "L"
        case kVK_ANSI_M: "M"
        case kVK_ANSI_N: "N"
        case kVK_ANSI_O: "O"
        case kVK_ANSI_P: "P"
        case kVK_ANSI_Q: "Q"
        case kVK_ANSI_R: "R"
        case kVK_ANSI_S: "S"
        case kVK_ANSI_T: "T"
        case kVK_ANSI_U: "U"
        case kVK_ANSI_V: "V"
        case kVK_ANSI_W: "W"
        case kVK_ANSI_X: "X"
        case kVK_ANSI_Y: "Y"
        case kVK_ANSI_Z: "Z"
        case kVK_ANSI_0: "0"
        case kVK_ANSI_1: "1"
        case kVK_ANSI_2: "2"
        case kVK_ANSI_3: "3"
        case kVK_ANSI_4: "4"
        case kVK_ANSI_5: "5"
        case kVK_ANSI_6: "6"
        case kVK_ANSI_7: "7"
        case kVK_ANSI_8: "8"
        case kVK_ANSI_9: "9"
        case kVK_ANSI_Comma: ","
        case kVK_ANSI_Period: "."
        case kVK_ANSI_Slash: "/"
        case kVK_Space: "Space"
        case kVK_Tab: "Tab"
        default: "Key\(keyCode)"
        }
    }
}

public enum HotkeyConflictChecker {
    private static let reserved: [(HotkeyCombo, String)] = [
        (HotkeyCombo(keyCode: UInt32(kVK_Space), modifiers: [.command]), "Spotlight search uses ⌘Space."),
        (HotkeyCombo(keyCode: UInt32(kVK_Tab), modifiers: [.command]), "macOS App Switcher uses ⌘Tab."),
        (HotkeyCombo(keyCode: UInt32(kVK_ANSI_C), modifiers: [.command]), "Standard Copy uses ⌘C."),
        (HotkeyCombo(keyCode: UInt32(kVK_ANSI_V), modifiers: [.command]), "Standard Paste uses ⌘V."),
        (HotkeyCombo(keyCode: UInt32(kVK_ANSI_X), modifiers: [.command]), "Standard Cut uses ⌘X."),
        (HotkeyCombo(keyCode: UInt32(kVK_ANSI_Q), modifiers: [.command]), "Quit Application uses ⌘Q."),
        (HotkeyCombo(keyCode: UInt32(kVK_ANSI_W), modifiers: [.command]), "Close Window uses ⌘W."),
        (HotkeyCombo(keyCode: UInt32(kVK_ANSI_H), modifiers: [.command]), "Hide Application uses ⌘H."),
        (HotkeyCombo(keyCode: UInt32(kVK_ANSI_3), modifiers: [.command, .shift]), "macOS Screenshot uses ⇧⌘3."),
        (HotkeyCombo(keyCode: UInt32(kVK_ANSI_4), modifiers: [.command, .shift]), "macOS Screenshot uses ⇧⌘4."),
        (HotkeyCombo(keyCode: UInt32(kVK_ANSI_5), modifiers: [.command, .shift]), "macOS Screenshot uses ⇧⌘5."),
        (HotkeyCombo(keyCode: UInt32(kVK_ANSI_Q), modifiers: [.command, .control]), "Lock Screen uses ⌃⌘Q."),
        (HotkeyCombo.lockedSettings, "ClipDock reserves ⌥⌘, for Settings so you can never get locked out."),
        (HotkeyCombo.defaultQueueNext, "ClipDock reserves ⇧⌘B for pasting the next Queue item."),
    ]

    public static let presetSafeCombos: [HotkeyCombo] = [
        .defaultOpenPanel,
        HotkeyCombo(keyCode: UInt32(kVK_ANSI_V), modifiers: [.command, .option]),
        HotkeyCombo(keyCode: UInt32(kVK_ANSI_C), modifiers: [.command, .shift]),
        HotkeyCombo(keyCode: UInt32(kVK_ANSI_V), modifiers: [.control, .shift]),
        HotkeyCombo(keyCode: UInt32(kVK_ANSI_H), modifiers: [.command, .shift]),
    ]

    public static func conflictReason(for combo: HotkeyCombo) -> String? {
        if combo.modifiers.isEmpty {
            return "Include at least one modifier key (⌘, ⌥, ⌃, or ⇧) so normal typing still works."
        }
        for (reservedCombo, reason) in reserved where reservedCombo == combo {
            return reason
        }
        return nil
    }

    public static func suggestedAlternatives(excluding current: HotkeyCombo) -> [HotkeyCombo] {
        presetSafeCombos.filter { $0 != current }
    }
}

/// Manages global macOS hotkeys via Carbon RegisterEventHotKey (zero external dependencies).
@MainActor
public final class GlobalHotkeyManager {
    private static let signature: OSType = 0x434C5044 // 'CLPD'
    private static let openPanelID: UInt32 = 1
    private static let lockedSettingsID: UInt32 = 2
    private static let queueNextID: UInt32 = 3

    private nonisolated(unsafe) var eventHandlerRef: EventHandlerRef?
    private nonisolated(unsafe) var openPanelRef: EventHotKeyRef?
    private nonisolated(unsafe) var settingsRef: EventHotKeyRef?
    private nonisolated(unsafe) var queueNextRef: EventHotKeyRef?

    public private(set) var openPanelRegistered: Bool = false
    public private(set) var lastRegistrationError: String?

    public var onOpenPanel: (() -> Void)?
    public var onOpenSettings: (() -> Void)?
    public var onQueueNext: (() -> Void)?

    public init() {}

    public func install(openPanelCombo: HotkeyCombo) {
        installEventHandlerIfNeeded()
        registerOpenPanel(openPanelCombo)
        registerLockedSettings()
        registerQueueNext()
    }

    public func registerOpenPanel(_ combo: HotkeyCombo) {
        if let openPanelRef {
            UnregisterEventHotKey(openPanelRef)
            self.openPanelRef = nil
        }

        let hkID = EventHotKeyID(signature: Self.signature, id: Self.openPanelID)
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(
            combo.keyCode,
            combo.modifiers.carbonFlags,
            hkID,
            GetApplicationEventTarget(),
            0,
            &ref
        )
        if status == noErr {
            self.openPanelRef = ref
            self.openPanelRegistered = true
            self.lastRegistrationError = nil
        } else {
            self.openPanelRegistered = false
            self.lastRegistrationError = "Shortcut \(combo.displayString) is already used by another app."
        }
    }

    private func registerLockedSettings() {
        if let settingsRef { UnregisterEventHotKey(settingsRef) }
        let combo = HotkeyCombo.lockedSettings
        let hkID = EventHotKeyID(signature: Self.signature, id: Self.lockedSettingsID)
        var ref: EventHotKeyRef?
        if RegisterEventHotKey(combo.keyCode, combo.modifiers.carbonFlags, hkID, GetApplicationEventTarget(), 0, &ref) == noErr {
            self.settingsRef = ref
        }
    }

    private func registerQueueNext() {
        if let queueNextRef { UnregisterEventHotKey(queueNextRef) }
        let combo = HotkeyCombo.defaultQueueNext
        let hkID = EventHotKeyID(signature: Self.signature, id: Self.queueNextID)
        var ref: EventHotKeyRef?
        if RegisterEventHotKey(combo.keyCode, combo.modifiers.carbonFlags, hkID, GetApplicationEventTarget(), 0, &ref) == noErr {
            self.queueNextRef = ref
        }
    }

    private func installEventHandlerIfNeeded() {
        guard eventHandlerRef == nil else { return }
        var eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let userData = Unmanaged.passUnretained(self).toOpaque()
        let callback: EventHandlerUPP = { _, event, userData in
            guard let event, let userData else { return noErr }
            var hkID = EventHotKeyID()
            let err = GetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &hkID
            )
            guard err == noErr else { return err }
            let manager = Unmanaged<GlobalHotkeyManager>.fromOpaque(userData).takeUnretainedValue()
            let firedID = hkID.id
            Task { @MainActor in
                switch firedID {
                case GlobalHotkeyManager.openPanelID: manager.onOpenPanel?()
                case GlobalHotkeyManager.lockedSettingsID: manager.onOpenSettings?()
                case GlobalHotkeyManager.queueNextID: manager.onQueueNext?()
                default: break
                }
            }
            return noErr
        }
        InstallEventHandler(GetApplicationEventTarget(), callback, 1, &eventSpec, userData, &eventHandlerRef)
    }

    deinit {
        if let openPanelRef { UnregisterEventHotKey(openPanelRef) }
        if let settingsRef { UnregisterEventHotKey(settingsRef) }
        if let queueNextRef { UnregisterEventHotKey(queueNextRef) }
        if let eventHandlerRef { RemoveEventHandler(eventHandlerRef) }
    }
}
