import CoreGraphics
import CoreMIDI
import Foundation

// MARK: - MIDITrigger

struct MIDITrigger: Codable, Hashable {

    enum Kind: String, Codable, CaseIterable {
        case noteOn       = "Note On"
        case noteOff      = "Note Off"
        case controlChange = "Control Change (CC)"
        case programChange = "Program Change"
        case pitchBend    = "Pitch Bend"
    }

    var kind: Kind
    /// nil = match any source
    var sourceID: Int32?
    /// nil = match any channel (1-16)
    var channel: Int?
    /// nil = match any note/CC/program number
    var number: Int?
    /// For noteOn velocity or CC value filtering; full range by default
    var valueRange: ClosedRange<Int> = 0...127

    // MARK: Matching

    func matches(_ event: MIDIEvent) -> Bool {
        switch (kind, event.kind) {
        case (.noteOn, .noteOn(let ch, let note, let vel)):
            return matchesSource(event.sourceID)
                && matchesChannel(ch)
                && matchesNumber(note)
                && valueRange.contains(vel)

        case (.noteOff, .noteOff(let ch, let note, _)):
            return matchesSource(event.sourceID)
                && matchesChannel(ch)
                && matchesNumber(note)

        case (.controlChange, .controlChange(let ch, let cc, let val)):
            return matchesSource(event.sourceID)
                && matchesChannel(ch)
                && matchesNumber(cc)
                && valueRange.contains(val)

        case (.programChange, .programChange(let ch, let prog)):
            return matchesSource(event.sourceID)
                && matchesChannel(ch)
                && matchesNumber(prog)

        case (.pitchBend, .pitchBend(let ch, _)):
            return matchesSource(event.sourceID)
                && matchesChannel(ch)

        default:
            return false
        }
    }

    private func matchesSource(_ id: MIDIUniqueID) -> Bool {
        guard let sid = sourceID else { return true }
        return sid == id
    }

    private func matchesChannel(_ ch: Int) -> Bool {
        guard let c = channel else { return true }
        return c == ch
    }

    private func matchesNumber(_ num: Int) -> Bool {
        guard let n = number else { return true }
        return n == num
    }

    // MARK: Display

    var displayString: String {
        var parts: [String] = [kind.rawValue]
        if let ch = channel { parts.append("Ch\(ch)") } else { parts.append("Any Ch") }
        if let n = number { parts.append("#\(n)") } else { parts.append("Any") }
        if kind == .noteOn || kind == .controlChange {
            if valueRange != 0...127 { parts.append("[\(valueRange.lowerBound)-\(valueRange.upperBound)]") }
        }
        return parts.joined(separator: " · ")
    }
}

// MARK: - ValueTransform

struct ValueTransform: Codable, Hashable {

    enum Mode: String, Codable, CaseIterable {
        case absolute        = "Absolute"       // fader / knob 0-127 → 0-1
        case relativeSigned  = "Relative (64±)" // endless encoder: 64=no change
        case relativeOffset  = "Relative (1/127)" // encoder: 1=up, 127=down
    }

    var inputMin: Double = 0
    var inputMax: Double = 127
    var outputMin: Double = 0
    var outputMax: Double = 1
    var inverted: Bool = false
    var mode: Mode = .absolute

    /// Map a raw MIDI value (0-127 or 0-16383 for pitch bend) to a normalized output.
    func apply(_ rawValue: Int) -> Double {
        let clamped = max(inputMin, min(inputMax, Double(rawValue)))
        let normalized = (clamped - inputMin) / (inputMax - inputMin)
        let scaled = outputMin + normalized * (outputMax - outputMin)
        return inverted ? (outputMax - scaled + outputMin) : scaled
    }

    /// Compute a signed relative delta for encoder-style CC.
    func relativeDelta(_ rawValue: Int) -> Double {
        switch mode {
        case .relativeSigned:
            // 64 = no change, 1-63 = up, 65-127 = down
            let delta = Double(rawValue) - 64.0
            return delta / 64.0 * (outputMax - outputMin)
        case .relativeOffset:
            if rawValue >= 1 && rawValue <= 63 {
                return Double(rawValue) / 63.0 * (outputMax - outputMin)
            } else if rawValue >= 65 {
                let downVal = Double(128 - rawValue) / 63.0
                return -downVal * (outputMax - outputMin)
            }
            return 0
        case .absolute:
            return 0
        }
    }
}

// MARK: - MIDIAction

struct MIDIAction: Codable, Hashable {

    enum ActionType: String, Codable, CaseIterable {
        // Audio
        case volumeUp     = "Volume Up"
        case volumeDown   = "Volume Down"
        case setVolume    = "Set Volume (CC)"
        case toggleMute   = "Toggle Mute"

        // Media
        case mediaPlayPause  = "Play / Pause"
        case mediaNext       = "Next Track"
        case mediaPrevious   = "Previous Track"
        case mediaFastForward = "Fast Forward"
        case mediaRewind     = "Rewind"

        // Keyboard
        case keyPress     = "Key Press"

        // Apps
        case launchApp    = "Launch App"
        case activateApp  = "Activate App"

        // Display (experimental)
        case brightnessUp   = "Brightness Up ⚠"
        case brightnessDown = "Brightness Down ⚠"

        var group: Group {
            switch self {
            case .volumeUp, .volumeDown, .setVolume, .toggleMute: return .audio
            case .mediaPlayPause, .mediaNext, .mediaPrevious, .mediaFastForward, .mediaRewind: return .media
            case .keyPress: return .keyboard
            case .launchApp, .activateApp: return .apps
            case .brightnessUp, .brightnessDown: return .display
            }
        }

        enum Group: String, CaseIterable {
            case audio    = "Audio"
            case media    = "Media"
            case keyboard = "Keyboard"
            case apps     = "Apps"
            case display  = "Display"
        }
    }

    var type: ActionType

    // --- Per-type parameters (optional; only relevant for the given type) ---

    /// Volume/Brightness step: 0.0-1.0  (default 0.05 = 5%)
    var step: Double?

    /// Value transform for continuous actions (setVolume, brightness from CC)
    var transform: ValueTransform?

    /// CGKeyCode raw value for keyPress
    var keyCode: UInt16?

    /// CGEventFlags.rawValue for keyPress
    var modifierFlags: UInt64?

    /// Bundle identifier for launchApp / activateApp
    var bundleIdentifier: String?

    // MARK: Defaults

    static func defaultAction(for type: ActionType) -> MIDIAction {
        switch type {
        case .volumeUp:        return MIDIAction(type: .volumeUp,   step: 0.05)
        case .volumeDown:      return MIDIAction(type: .volumeDown, step: 0.05)
        case .brightnessUp:    return MIDIAction(type: .brightnessUp,   step: 0.05)
        case .brightnessDown:  return MIDIAction(type: .brightnessDown, step: 0.05)
        case .setVolume:       return MIDIAction(type: .setVolume,  transform: ValueTransform())
        case .keyPress:        return MIDIAction(type: .keyPress, keyCode: 0, modifierFlags: 0)
        case .launchApp:       return MIDIAction(type: .launchApp, bundleIdentifier: "")
        case .activateApp:     return MIDIAction(type: .activateApp, bundleIdentifier: "")
        default:               return MIDIAction(type: type)
        }
    }

    // MARK: Display

    var displayString: String {
        switch type {
        case .volumeUp:        return "Vol ↑ \(Int((step ?? 0.05) * 100))%"
        case .volumeDown:      return "Vol ↓ \(Int((step ?? 0.05) * 100))%"
        case .brightnessUp:    return "Bright ↑ \(Int((step ?? 0.05) * 100))%"
        case .brightnessDown:  return "Bright ↓ \(Int((step ?? 0.05) * 100))%"
        case .keyPress:
            if let code = keyCode {
                return "Key \(KeyNameHelper.name(for: code, flags: CGEventFlags(rawValue: modifierFlags ?? 0)))"
            }
            return type.rawValue
        case .launchApp, .activateApp:
            return "\(type.rawValue): \(bundleIdentifier ?? "—")"
        default:
            return type.rawValue
        }
    }
}

// MARK: - MIDIMapping

struct MIDIMapping: Codable, Identifiable {

    enum Behavior: String, Codable, CaseIterable {
        case button     = "Button"      // debounce, fire on trigger
        case continuous = "Continuous"  // throttle/coalesce, latest-value-wins
    }

    var id: UUID = UUID()
    var name: String
    var trigger: MIDITrigger
    var action: MIDIAction
    var behavior: Behavior = .button
    var isEnabled: Bool = true

    /// Cooldown in ms to debounce button presses
    var cooldownMs: Int = 50
}

// MARK: - KeyNameHelper

enum KeyNameHelper {
    static func name(for keyCode: UInt16, flags: CGEventFlags) -> String {
        var parts: [String] = []
        if flags.contains(.maskCommand) { parts.append("⌘") }
        if flags.contains(.maskShift)   { parts.append("⇧") }
        if flags.contains(.maskAlternate) { parts.append("⌥") }
        if flags.contains(.maskControl) { parts.append("⌃") }

        let keyName: String
        switch keyCode {
        case 0: keyName = "A"; case 1: keyName = "S"; case 2: keyName = "D"
        case 3: keyName = "F"; case 4: keyName = "H"; case 5: keyName = "G"
        case 6: keyName = "Z"; case 7: keyName = "X"; case 8: keyName = "C"
        case 9: keyName = "V"; case 11: keyName = "B"; case 12: keyName = "Q"
        case 13: keyName = "W"; case 14: keyName = "E"; case 15: keyName = "R"
        case 16: keyName = "Y"; case 17: keyName = "T"; case 31: keyName = "O"
        case 32: keyName = "U"; case 34: keyName = "I"; case 35: keyName = "P"
        case 37: keyName = "L"; case 38: keyName = "J"; case 40: keyName = "K"
        case 45: keyName = "N"; case 46: keyName = "M"
        case 36: keyName = "↩"; case 48: keyName = "⇥"; case 49: keyName = "Space"
        case 51: keyName = "⌫"; case 53: keyName = "Esc"
        case 123: keyName = "←"; case 124: keyName = "→"
        case 125: keyName = "↓"; case 126: keyName = "↑"
        case 96: keyName = "F5"; case 97: keyName = "F6"; case 98: keyName = "F7"
        case 99: keyName = "F3"; case 100: keyName = "F8"; case 101: keyName = "F9"
        case 103: keyName = "F11"; case 109: keyName = "F10"; case 111: keyName = "F12"
        case 105: keyName = "F13"; case 107: keyName = "F14"; case 113: keyName = "F15"
        default: keyName = "Key\(keyCode)"
        }
        parts.append(keyName)
        return parts.joined()
    }
}
