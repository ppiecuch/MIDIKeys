import AppKit
import Foundation

// MARK: - ActionExecutor

/// Consumes the MIDIManager event stream, matches against enabled mappings,
/// and dispatches macOS actions with per-mapping debounce / throttle.
class ActionExecutor {

    static let shared = ActionExecutor()

    private var task: Task<Void, Never>?

    // Per-mapping last-fire timestamp for debounce
    private var lastFired: [UUID: Date] = [:]
    // Per-mapping last throttled value for continuous coalesce
    private var pendingContinuous: [UUID: Double] = [:]
    private var throttleTasks: [UUID: Task<Void, Never>] = [:]

    private init() {}

    // MARK: - Start / Stop

    func start() {
        task = Task.detached(priority: .userInitiated) { [weak self] in
            guard let self else { return }
            for await event in MIDIManager.shared.eventStream {
                await self.handle(event)
            }
        }
        print("[ActionExecutor] Started")
    }

    func stop() {
        task?.cancel()
        task = nil
    }

    // MARK: - Event Dispatch

    private func handle(_ event: MIDIEvent) async {
        let mappings = await MainActor.run { MappingStore.shared.mappings }

        for mapping in mappings where mapping.isEnabled {
            guard mapping.trigger.matches(event) else { continue }

            switch mapping.behavior {
            case .button:
                await fireButton(mapping: mapping, event: event)
            case .continuous:
                await fireContinuous(mapping: mapping, event: event)
            }
        }
    }

    // MARK: - Button (debounce)

    private func fireButton(mapping: MIDIMapping, event: MIDIEvent) async {
        let now = Date()
        let cooldown = TimeInterval(mapping.cooldownMs) / 1000.0
        if let last = lastFired[mapping.id], now.timeIntervalSince(last) < cooldown {
            return
        }
        lastFired[mapping.id] = now
        await execute(mapping.action, event: event)
    }

    // MARK: - Continuous (throttle / latest-value-wins, 16 ms)

    private func fireContinuous(mapping: MIDIMapping, event: MIDIEvent) async {
        let rawValue = extractValue(from: event)
        let transform = mapping.action.transform ?? ValueTransform()

        let outputValue: Double
        if transform.mode == .absolute {
            outputValue = transform.apply(rawValue)
        } else {
            outputValue = transform.relativeDelta(rawValue)
        }

        pendingContinuous[mapping.id] = outputValue

        guard throttleTasks[mapping.id] == nil else { return }

        throttleTasks[mapping.id] = Task {
            try? await Task.sleep(nanoseconds: 16_000_000)  // ~60 fps
            let value = self.pendingContinuous.removeValue(forKey: mapping.id) ?? outputValue
            self.throttleTasks.removeValue(forKey: mapping.id)
            await self.executeContinuous(mapping.action, value: value)
        }
    }

    // MARK: - Value Extraction

    private func extractValue(from event: MIDIEvent) -> Int {
        switch event.kind {
        case .controlChange(_, _, let value): return value
        case .noteOn(_, _, let velocity):     return velocity
        case .pitchBend(_, let value):        return value
        default:                              return 0
        }
    }

    // MARK: - Execute (button actions)

    private func execute(_ action: MIDIAction, event: MIDIEvent) async {
        await MainActor.run {
            switch action.type {
            case .volumeUp:
                AudioActions.adjustVolume(by: Float(action.step ?? 0.05))
            case .volumeDown:
                AudioActions.adjustVolume(by: -Float(action.step ?? 0.05))
            case .toggleMute:
                AudioActions.toggleMute()
            case .mediaPlayPause:
                MediaKeyActions.playPause()
            case .mediaNext:
                MediaKeyActions.nextTrack()
            case .mediaPrevious:
                MediaKeyActions.prevTrack()
            case .mediaFastForward:
                MediaKeyActions.fastForward()
            case .mediaRewind:
                MediaKeyActions.rewind()
            case .keyPress:
                if let code = action.keyCode {
                    let flags = CGEventFlags(rawValue: action.modifierFlags ?? 0)
                    KeyboardActions.pressKey(keyCode: code, modifiers: flags)
                }
            case .launchApp:
                if let bid = action.bundleIdentifier,
                   let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bid) {
                    NSWorkspace.shared.open(url)
                }
            case .activateApp:
                if let bid = action.bundleIdentifier {
                    NSWorkspace.shared.runningApplications
                        .first(where: { $0.bundleIdentifier == bid })?
                        .activate(options: .activateIgnoringOtherApps)
                }
            case .brightnessUp:
                BrightnessActions.adjustBrightness(by: Float(action.step ?? 0.05))
            case .brightnessDown:
                BrightnessActions.adjustBrightness(by: -Float(action.step ?? 0.05))
            case .setVolume:
                break  // handled via executeContinuous
            }
        }
    }

    // MARK: - Execute (continuous actions)

    private func executeContinuous(_ action: MIDIAction, value: Double) async {
        await MainActor.run {
            switch action.type {
            case .setVolume:
                AudioActions.setVolume(Float(value))
            case .volumeUp:
                AudioActions.adjustVolume(by: Float(value))
            case .volumeDown:
                AudioActions.adjustVolume(by: -Float(value))
            case .brightnessUp:
                BrightnessActions.adjustBrightness(by: Float(value))
            case .brightnessDown:
                BrightnessActions.adjustBrightness(by: -Float(value))
            default:
                break
            }
        }
    }
}
