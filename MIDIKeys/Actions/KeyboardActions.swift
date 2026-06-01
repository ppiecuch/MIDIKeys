import AppKit
import ApplicationServices
import CoreGraphics
import Foundation

// MARK: - KeyboardActions

enum KeyboardActions {

    /// Returns true if the Accessibility permission is granted.
    static var isAccessibilityGranted: Bool {
        AXIsProcessTrusted()
    }

    /// Post a key-down + key-up pair with optional modifier flags.
    static func pressKey(keyCode: UInt16, modifiers: CGEventFlags = []) {
        guard isAccessibilityGranted else {
            print("[KeyboardActions] Accessibility not granted – skipping key press")
            return
        }

        let source = CGEventSource(stateID: .hidSystemState)

        guard
            let keyDown = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true),
            let keyUp   = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false)
        else { return }

        keyDown.flags = modifiers
        keyUp.flags   = modifiers

        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)
    }

    /// Open System Settings → Privacy → Accessibility for the user to grant permission.
    static func openAccessibilityPreferences() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
        NSWorkspace.shared.open(url)
    }
}
