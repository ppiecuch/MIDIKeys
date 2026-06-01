import AppKit
import CoreGraphics
import Foundation

// MARK: - Media key codes (NX_ constants)

private enum NXKeyCode {
    static let soundUp:      Int32 = 0
    static let soundDown:    Int32 = 1
    static let mute:         Int32 = 7
    static let play:         Int32 = 16
    static let next:         Int32 = 17
    static let previous:     Int32 = 18
    static let fastForward:  Int32 = 19
    static let rewind:       Int32 = 20
}

// MARK: - MediaKeyActions

enum MediaKeyActions {

    static func playPause()    { press(NXKeyCode.play) }
    static func nextTrack()    { press(NXKeyCode.next) }
    static func prevTrack()    { press(NXKeyCode.previous) }
    static func fastForward()  { press(NXKeyCode.fastForward) }
    static func rewind()       { press(NXKeyCode.rewind) }

    // MARK: - Private

    private static func press(_ keyCode: Int32) {
        post(keyCode, down: true)
        post(keyCode, down: false)
    }

    private static func post(_ keyCode: Int32, down: Bool) {
        let flags = NSEvent.ModifierFlags(rawValue: 0)
        let keyFlags: Int32 = down ? 0x0A : 0x0B
        let data1 = Int((keyCode << 16) | (keyFlags << 8))

        guard let event = NSEvent.otherEvent(
            with: .systemDefined,
            location: .zero,
            modifierFlags: flags,
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: 0,
            context: nil,
            subtype: 8,         // NX_SUBTYPE_AUX_CONTROL_BUTTONS
            data1: data1,
            data2: -1
        ) else { return }

        event.cgEvent?.post(tap: .cgAnnotatedSessionEventTap)
    }
}
