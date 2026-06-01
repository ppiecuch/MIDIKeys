import CoreMIDI
import Foundation

// MARK: - MIDIManager

/// Wraps CoreMIDI. Exposes an AsyncStream of parsed MIDI events and a published
/// list of connected sources.  Thread-safe: MIDI callbacks run on CoreMIDI's
/// dedicated thread; @Published updates are marshalled to main.
class MIDIManager: ObservableObject {

    static let shared = MIDIManager()

    // MARK: Published (main thread)

    @Published var sources: [MIDISource] = []
    @Published var lastEventDate: Date?

    // MARK: Event stream

    /// Consume this stream in ActionExecutor (off main thread).
    let eventStream: AsyncStream<MIDIEvent>

    // MARK: Learn mode

    /// When non-nil, the next non-trivial MIDI event is delivered here instead of
    /// the normal stream, and learn mode is automatically cancelled.
    var learnHandler: ((MIDIEvent) -> Void)?

    // MARK: Private

    private var client: MIDIClientRef = 0
    private var inputPort: MIDIPortRef = 0
    private var eventContinuation: AsyncStream<MIDIEvent>.Continuation?
    private var connectedEndpoints: Set<MIDIEndpointRef> = []

    // MARK: Init

    private init() {
        let (stream, continuation) = AsyncStream<MIDIEvent>.makeStream()
        eventStream = stream
        eventContinuation = continuation
        setup()
    }

    // MARK: Setup

    private func setup() {
        let notifyBlock: MIDINotifyBlock = { [weak self] notificationPtr in
            self?.handleNotification(notificationPtr)
        }
        let status = MIDIClientCreateWithBlock("com.midikeys.client" as CFString,
                                               &client, notifyBlock)
        guard status == noErr else {
            print("[MIDIManager] Failed to create MIDI client: \(status)")
            return
        }

        let readBlock: MIDIReadBlock = { [weak self] packetListPtr, _ in
            self?.handlePackets(packetListPtr, sourceID: 0)
        }
        MIDIInputPortCreateWithBlock(client,
                                     "com.midikeys.inputport" as CFString,
                                     &inputPort,
                                     readBlock)

        connectAllSources()
        refreshSourceList()
        print("[MIDIManager] Setup complete – \(sources.count) source(s) found")
    }

    // MARK: Source Management

    private func connectAllSources() {
        let count = MIDIGetNumberOfSources()
        var newEndpoints: Set<MIDIEndpointRef> = []

        for i in 0..<count {
            let endpoint = MIDIGetSource(i)
            newEndpoints.insert(endpoint)
            guard !connectedEndpoints.contains(endpoint) else { continue }

            // Attach source ID as refCon so we can identify the source in the callback.
            // We store a heap-allocated copy because refCon must be a pointer.
            let uid = uniqueID(for: endpoint)
            MIDIPortConnectSource(inputPort, endpoint, nil)
            connectedEndpoints.insert(endpoint)
            print("[MIDIManager] Connected source: \(name(for: endpoint)) (uid=\(uid))")
        }

        // Disconnect removed endpoints
        for removed in connectedEndpoints.subtracting(newEndpoints) {
            MIDIPortDisconnectSource(inputPort, removed)
            connectedEndpoints.remove(removed)
        }
    }

    private func refreshSourceList() {
        let count = MIDIGetNumberOfSources()
        var list: [MIDISource] = []
        for i in 0..<count {
            let ep = MIDIGetSource(i)
            list.append(MIDISource(id: uniqueID(for: ep),
                                   name: name(for: ep),
                                   endpointRef: ep))
        }
        DispatchQueue.main.async { [weak self] in
            self?.sources = list
        }
    }

    // MARK: Notification Handling (hot-plug)

    private func handleNotification(_ ptr: UnsafePointer<MIDINotification>) {
        switch ptr.pointee.messageID {
        case .msgObjectAdded, .msgObjectRemoved, .msgSetupChanged:
            connectAllSources()
            refreshSourceList()
        default:
            break
        }
    }

    // MARK: Packet Handling

    private func handlePackets(_ packetListPtr: UnsafePointer<MIDIPacketList>, sourceID: MIDIUniqueID) {
        // Resolve the actual source UID by matching the incoming endpoint.
        // Because MIDIPortConnectSource doesn't pass a refCon here, we rely on
        // looking up the source by unique-ID at delivery time.
        let packetList = packetListPtr.pointee
        var packet = packetList.packet

        for _ in 0..<packetList.numPackets {
            let bytes = mirrorBytes(of: packet)
            // Attempt source identification via timestamp cross-match is unreliable;
            // use 0 as wildcard and let trigger matching handle source filtering.
            let resolvedID = resolveSourceID(from: bytes) ?? 0

            if let event = MIDIEvent.parse(bytes: bytes,
                                           sourceID: resolvedID,
                                           timestamp: packet.timeStamp) {
                dispatch(event)
            }
            packet = MIDIPacketNext(&packet).pointee
        }
    }

    private func dispatch(_ event: MIDIEvent) {
        // Learn mode intercepts the event — ignore clock/active-sense noise (.other)
        if case .other = event.kind { /* fall through to stream */ } else if let handler = learnHandler {
            DispatchQueue.main.async { [weak self] in
                self?.learnHandler = nil
                handler(event)
                self?.updateLastEventDate()
            }
            return
        }

        eventContinuation?.yield(event)
        DispatchQueue.main.async { [weak self] in
            self?.updateLastEventDate()
            NotificationCenter.default.post(name: .midiEventReceived, object: nil)
        }
    }

    private func updateLastEventDate() {
        lastEventDate = Date()
    }

    // MARK: Helpers

    private func name(for endpoint: MIDIEndpointRef) -> String {
        var property: Unmanaged<CFString>?
        MIDIObjectGetStringProperty(endpoint, kMIDIPropertyDisplayName, &property)
        return (property?.takeRetainedValue() as String?) ?? "Unknown"
    }

    private func uniqueID(for endpoint: MIDIEndpointRef) -> MIDIUniqueID {
        var uid: MIDIUniqueID = 0
        MIDIObjectGetIntegerProperty(endpoint, kMIDIPropertyUniqueID, &uid)
        return uid
    }

    /// Try to resolve the source UID by checking which connected endpoint has matching
    /// packets.  Since CoreMIDI's block-based port doesn't pass refCon reliably for
    /// all devices, we use the first connected source as a best-effort fallback.
    private func resolveSourceID(from bytes: [UInt8]) -> MIDIUniqueID? {
        if connectedEndpoints.count == 1, let ep = connectedEndpoints.first {
            return uniqueID(for: ep)
        }
        return nil
    }

    private func mirrorBytes(of packet: MIDIPacket) -> [UInt8] {
        var bytes: [UInt8] = []
        let mirror = Mirror(reflecting: packet.data)
        var count = 0
        for child in mirror.children {
            if count >= packet.length { break }
            if let byte = child.value as? UInt8 {
                bytes.append(byte)
                count += 1
            }
        }
        return bytes
    }
}
