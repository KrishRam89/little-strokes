import AppKit
import ApplicationServices
import LittleStrokesCore

public struct CapturedKeyEvent: Sendable {
    public let keyCode: UInt16
    public let character: String
    public let modifiers: KeyModifierFlags
    public let isRepeat: Bool
    public let simultaneousKeys: Int
    public let timestamp: TimeInterval
}

/// Locks down the Mac during toddler play using:
/// 1. System-level CGEventTap (swallows Cmd+Tab, Cmd+Q, Cmd+Space, Mission Control, media keys, etc.)
/// 2. NSApplication Kiosk PresentationOptions (hides Dock & Menu Bar, disables Process Switching & Force Quit)
/// 3. Fallback local NSEvent monitor so play mode & reliable parent exit ALWAYS work even before Accessibility is enabled.
@MainActor
public final class SystemLockManager {
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var localKeyMonitor: Any?
    private var heldKeyCodes: Set<UInt16> = []

    public private(set) var isLocked: Bool = false
    public private(set) var isGlobalTapActive: Bool = false

    public let exitDetector = ExitDetector(phrase: "exit", maxInterKeyInterval: 4.0)

    public var onKeyDown: ((CapturedKeyEvent) -> Void)?
    public var onSpecialSystemKey: (() -> Void)?
    public var onParentExit: ((ExitReason) -> Void)?
    public var onManualWindDown: (() -> Void)?

    public init() {}

    public static func isAccessibilityTrusted(prompt: Bool = false) -> Bool {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: prompt] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    public static func openAccessibilitySettings() {
        _ = isAccessibilityTrusted(prompt: true)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    /// Activates toddler-safe lock mode. Returns true if full global CGEventTap is active.
    @discardableResult
    public func engageLock() -> Bool {
        disengageLock()
        exitDetector.reset()
        heldKeyCodes.removeAll()

        // Kiosk presentation options hide Dock & Menu Bar and disable OS app switching / force quit
        let kioskOptions: NSApplication.PresentationOptions = [
            .hideDock,
            .hideMenuBar,
            .disableProcessSwitching,
            .disableForceQuit,
            .disableSessionTermination,
            .disableHideApplication,
            .disableAppleMenu
        ]
        NSApp.presentationOptions = kioskOptions
        isLocked = true

        // Try global CGEventTap first (requires Accessibility permission)
        if installGlobalEventTap() {
            isGlobalTapActive = true
            return true
        } else {
            // Fallback to local event monitor so toddler play & reliable exit still work immediately
            isGlobalTapActive = false
            installLocalEventMonitor()
            return false
        }
    }

    public func disengageLock() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
            if let src = runLoopSource {
                CFRunLoopRemoveSource(CFRunLoopGetMain(), src, .commonModes)
            }
            CFMachPortInvalidate(tap)
        }
        eventTap = nil
        runLoopSource = nil

        if let monitor = localKeyMonitor {
            NSEvent.removeMonitor(monitor)
            localKeyMonitor = nil
        }

        heldKeyCodes.removeAll()
        exitDetector.reset()
        NSApp.presentationOptions = []
        isGlobalTapActive = false
        isLocked = false
    }

    // MARK: - Global CGEventTap

    private func installGlobalEventTap() -> Bool {
        // Intercept keyDown, keyUp, flagsChanged, AND system-defined media/special keys (rawValue 14)
        let keyDownMask = CGEventMask(1 << CGEventType.keyDown.rawValue)
        let keyUpMask = CGEventMask(1 << CGEventType.keyUp.rawValue)
        let flagsMask = CGEventMask(1 << CGEventType.flagsChanged.rawValue)
        let systemDefinedMask = CGEventMask(1 << 14) // NX_SYSDEFINED (volume, brightness, Mission Control, etc.)
        let mask = keyDownMask | keyUpMask | flagsMask | systemDefinedMask

        let userInfo = Unmanaged.passUnretained(self).toOpaque()
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, refcon -> Unmanaged<CGEvent>? in
                guard let refcon else { return Unmanaged.passUnretained(event) }
                let manager = Unmanaged<SystemLockManager>.fromOpaque(refcon).takeUnretainedValue()
                return manager.handleGlobalCGEvent(type: type, event: event)
            },
            userInfo: userInfo
        ) else {
            return false
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        self.eventTap = tap
        self.runLoopSource = source
        return true
    }

    private func handleGlobalCGEvent(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = eventTap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            return Unmanaged.passUnretained(event)
        }

        // Swallow system-defined special keys (brightness, Mission Control, Launchpad, media keys)
        if type.rawValue == 14 {
            onSpecialSystemKey?()
            return nil
        }

        let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
        let mods = Self.convertCGFlags(event.flags)

        switch type {
        case .keyUp:
            heldKeyCodes.remove(keyCode)
            return nil

        case .flagsChanged:
            // Swallow standalone modifier taps (Cmd, Fn/Globe, Option, Ctrl) so they don't open Spotlight/Emoji/Dictation
            return nil

        case .keyDown:
            let isRepeat = event.getIntegerValueField(.keyboardEventAutorepeat) != 0
            let character = Self.extractUnicodeString(from: event)
            let now = ProcessInfo.processInfo.systemUptime

            // Check parent exit FIRST (guaranteed reliable escape!)
            if let reason = exitDetector.processKeyDown(
                keyCode: keyCode,
                character: character,
                modifiers: mods,
                isRepeat: isRepeat,
                timestamp: now
            ) {
                DispatchQueue.main.async { [weak self] in
                    self?.onParentExit?(reason)
                }
                return nil
            }

            // Check parent manual wind-down shortcut (Ctrl + Option + Cmd + W)
            if ExitDetector.isManualWindDownShortcut(keyCode: keyCode, character: character, modifiers: mods) {
                DispatchQueue.main.async { [weak self] in
                    self?.onManualWindDown?()
                }
                return nil
            }

            heldKeyCodes.insert(keyCode)
            let simultaneous = max(1, heldKeyCodes.count)

            let captured = CapturedKeyEvent(
                keyCode: keyCode,
                character: character,
                modifiers: mods,
                isRepeat: isRepeat,
                simultaneousKeys: simultaneous,
                timestamp: now
            )
            onKeyDown?(captured)
            // Return nil to completely swallow the keystroke so macOS / other apps never see it!
            return nil

        default:
            return Unmanaged.passUnretained(event)
        }
    }

    // MARK: - Local Fallback Monitor (when Accessibility is not yet granted)

    private func installLocalEventMonitor() {
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp, .flagsChanged]) { [weak self] event in
            guard let self else { return event }
            let keyCode = event.keyCode
            let mods = Self.convertNSFlags(event.modifierFlags)

            switch event.type {
            case .keyUp:
                self.heldKeyCodes.remove(keyCode)
                return nil
            case .flagsChanged:
                return nil
            case .keyDown:
                let char = event.charactersIgnoringModifiers ?? ""
                let now = ProcessInfo.processInfo.systemUptime

                if let reason = self.exitDetector.processKeyDown(
                    keyCode: keyCode,
                    character: char,
                    modifiers: mods,
                    isRepeat: event.isARepeat,
                    timestamp: now
                ) {
                    DispatchQueue.main.async {
                        self.onParentExit?(reason)
                    }
                    return nil
                }

                if ExitDetector.isManualWindDownShortcut(keyCode: keyCode, character: char, modifiers: mods) {
                    DispatchQueue.main.async {
                        self.onManualWindDown?()
                    }
                    return nil
                }

                self.heldKeyCodes.insert(keyCode)
                let captured = CapturedKeyEvent(
                    keyCode: keyCode,
                    character: char,
                    modifiers: mods,
                    isRepeat: event.isARepeat,
                    simultaneousKeys: max(1, self.heldKeyCodes.count),
                    timestamp: now
                )
                self.onKeyDown?(captured)
                return nil
            default:
                return event
            }
        }
    }

    // MARK: - Conversions

    private static func extractUnicodeString(from event: CGEvent) -> String {
        var length = 0
        var buffer = [UniChar](repeating: 0, count: 4)
        event.keyboardGetUnicodeString(maxStringLength: 4, actualStringLength: &length, unicodeString: &buffer)
        guard length > 0 else { return "" }
        return String(utf16CodeUnits: buffer, count: length)
    }

    private static func convertCGFlags(_ flags: CGEventFlags) -> KeyModifierFlags {
        var result: KeyModifierFlags = []
        if flags.contains(.maskCommand) { result.insert(.command) }
        if flags.contains(.maskAlternate) { result.insert(.option) }
        if flags.contains(.maskControl) { result.insert(.control) }
        if flags.contains(.maskShift) { result.insert(.shift) }
        if flags.contains(.maskSecondaryFn) { result.insert(.function) }
        return result
    }

    private static func convertNSFlags(_ flags: NSEvent.ModifierFlags) -> KeyModifierFlags {
        var result: KeyModifierFlags = []
        if flags.contains(.command) { result.insert(.command) }
        if flags.contains(.option) { result.insert(.option) }
        if flags.contains(.control) { result.insert(.control) }
        if flags.contains(.shift) { result.insert(.shift) }
        if flags.contains(.function) { result.insert(.function) }
        return result
    }
}
