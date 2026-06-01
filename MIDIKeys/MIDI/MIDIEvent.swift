import CoreMIDI
import Foundation

// MARK: - MIDISource

struct MIDISource: Identifiable, Hashable {
    let id: MIDIUniqueID
    let name: String
    let endpointRef: MIDIEndpointRef

    func hash(into hasher: inout Hasher) { hasher.combine(id) }
    static func == (lhs: MIDISource, rhs: MIDISource) -> Bool { lhs.id == rhs.id }
}

// MARK: - MIDIEvent

struct MIDIEvent {
    enum Kind {
        case noteOn(channel: Int, note: Int, velocity: Int)
        case noteOff(channel: Int, note: Int, velocity: Int)
        case controlChange(channel: Int, controller: Int, value: Int)
        case programChange(channel: Int, program: Int)
        case pitchBend(channel: Int, value: Int)   // 0-16383; 8192 = center
        case other
    }

    let kind: Kind
    let sourceID: MIDIUniqueID
    let timestamp: MIDITimeStamp

    // Human-readable description for the Learn UI
    var displayString: String {
        switch kind {
        case .noteOn(let ch, let note, let vel):
            return "Note On  Ch\(ch)  \(Self.noteName(note))  vel \(vel)"
        case .noteOff(let ch, let note, _):
            return "Note Off  Ch\(ch)  \(Self.noteName(note))"
        case .controlChange(let ch, let cc, let val):
            return "CC \(cc)  Ch\(ch)  val \(val)"
        case .programChange(let ch, let prog):
            return "PC \(prog)  Ch\(ch)"
        case .pitchBend(let ch, let val):
            return "Pitch Bend  Ch\(ch)  \(val)"
        case .other:
            return "Other"
        }
    }

    private static func noteName(_ number: Int) -> String {
        let names = ["C","C#","D","D#","E","F","F#","G","G#","A","A#","B"]
        let octave = (number / 12) - 1
        return "\(names[number % 12])\(octave)"
    }
}

// MARK: - Parsing

extension MIDIEvent {
    /// Parse a raw MIDI packet into a MIDIEvent, filtering clock/active sensing.
    static func parse(bytes: [UInt8], sourceID: MIDIUniqueID, timestamp: MIDITimeStamp) -> MIDIEvent? {
        guard let status = bytes.first else { return nil }

        // Filter system realtime messages (clock=0xF8, active sensing=0xFE, etc.)
        if status >= 0xF4 { return nil }

        let messageType = status & 0xF0
        let channel = Int(status & 0x0F) + 1  // 1-based

        switch messageType {
        case 0x80:  // Note Off
            guard bytes.count >= 3 else { return nil }
            return MIDIEvent(kind: .noteOff(channel: channel, note: Int(bytes[1]), velocity: Int(bytes[2])),
                             sourceID: sourceID, timestamp: timestamp)

        case 0x90:  // Note On (velocity 0 → treated as Note Off)
            guard bytes.count >= 3 else { return nil }
            let note = Int(bytes[1]), vel = Int(bytes[2])
            if vel == 0 {
                return MIDIEvent(kind: .noteOff(channel: channel, note: note, velocity: 0),
                                 sourceID: sourceID, timestamp: timestamp)
            }
            return MIDIEvent(kind: .noteOn(channel: channel, note: note, velocity: vel),
                             sourceID: sourceID, timestamp: timestamp)

        case 0xB0:  // Control Change
            guard bytes.count >= 3 else { return nil }
            return MIDIEvent(kind: .controlChange(channel: channel, controller: Int(bytes[1]), value: Int(bytes[2])),
                             sourceID: sourceID, timestamp: timestamp)

        case 0xC0:  // Program Change
            guard bytes.count >= 2 else { return nil }
            return MIDIEvent(kind: .programChange(channel: channel, program: Int(bytes[1])),
                             sourceID: sourceID, timestamp: timestamp)

        case 0xE0:  // Pitch Bend (14-bit, LSB first)
            guard bytes.count >= 3 else { return nil }
            let lsb = Int(bytes[1]), msb = Int(bytes[2])
            let value = (msb << 7) | lsb  // 0-16383
            return MIDIEvent(kind: .pitchBend(channel: channel, value: value),
                             sourceID: sourceID, timestamp: timestamp)

        default:
            return MIDIEvent(kind: .other, sourceID: sourceID, timestamp: timestamp)
        }
    }
}
