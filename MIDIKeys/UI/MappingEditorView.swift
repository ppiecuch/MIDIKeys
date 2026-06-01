import CoreGraphics
import SwiftUI

// MARK: - MappingEditorView

struct MappingEditorView: View {

    // Pass nil to create a new mapping, non-nil to edit
    var existing: MIDIMapping?
    var onSave: (MIDIMapping) -> Void
    var onCancel: () -> Void

    // MARK: State

    @State private var name: String = ""
    @State private var trigger: MIDITrigger = MIDITrigger(kind: .noteOn)
    @State private var actionType: MIDIAction.ActionType = .mediaPlayPause
    @State private var action: MIDIAction = .defaultAction(for: .mediaPlayPause)
    @State private var behavior: MIDIMapping.Behavior = .button

    // Learn mode
    @State private var isLearning = false
    @State private var learnedLabel: String = "Touch a control…"

    // MARK: Body

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {

            // ── Header ──────────────────────────────────────────────────────
            HStack {
                Text(existing == nil ? "New Mapping" : "Edit Mapping")
                    .font(.headline)
                Spacer()
                Button("Cancel") { onCancel() }
                    .controlSize(.small)
                Button("Save") { save() }
                    .controlSize(.small)
                    .buttonStyle(.borderedProminent)
                    .disabled(!canSave)
            }
            .padding()

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {

                    // ── Name ────────────────────────────────────────────────
                    LabeledRow("Name") {
                        TextField("Optional label", text: $name)
                            .textFieldStyle(.roundedBorder)
                    }

                    Divider()

                    // ── MIDI Trigger ─────────────────────────────────────────
                    Text("MIDI Trigger").font(.subheadline).foregroundColor(.secondary)

                    LabeledRow("Type") {
                        Picker("", selection: $trigger.kind) {
                            ForEach(MIDITrigger.Kind.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                        }
                        .labelsHidden()
                        .frame(maxWidth: .infinity)
                    }

                    LabeledRow("Channel") {
                        ChannelPicker(selection: $trigger.channel)
                    }

                    if trigger.kind != .pitchBend {
                        LabeledRow("Number") {
                            NumberOrAnyPicker(label: "Note / CC / PC",
                                             range: 0...127,
                                             selection: $trigger.number)
                        }
                    }

                    if trigger.kind == .noteOn || trigger.kind == .controlChange {
                        LabeledRow("Value range") {
                            RangeSliderRow(range: $trigger.valueRange)
                        }
                    }

                    // Learn button
                    HStack {
                        Spacer()
                        Button(action: toggleLearn) {
                            Label(isLearning ? learnedLabel : "Learn MIDI…",
                                  systemImage: isLearning ? "waveform" : "antenna.radiowaves.left.and.right")
                        }
                        .controlSize(.small)
                        .foregroundColor(isLearning ? .orange : .accentColor)
                        Spacer()
                    }

                    Divider()

                    // ── Action ────────────────────────────────────────────────
                    Text("Action").font(.subheadline).foregroundColor(.secondary)

                    LabeledRow("Type") {
                        Picker("", selection: $actionType) {
                            ForEach(MIDIAction.ActionType.Group.allCases, id: \.self) { group in
                                Section(group.rawValue) {
                                    ForEach(MIDIAction.ActionType.allCases.filter { $0.group == group }, id: \.self) {
                                        Text($0.rawValue).tag($0)
                                    }
                                }
                            }
                        }
                        .labelsHidden()
                        .frame(maxWidth: .infinity)
                        .onChange(of: actionType) { newType in
                            action = .defaultAction(for: newType)
                            behavior = (newType == .setVolume) ? .continuous : .button
                        }
                    }

                    // Per-action parameters
                    ActionParamsView(action: $action)

                    LabeledRow("Behavior") {
                        Picker("", selection: $behavior) {
                            ForEach(MIDIMapping.Behavior.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                        }
                        .labelsHidden()
                        .pickerStyle(.segmented)
                    }
                }
                .padding()
            }
        }
        .frame(width: 380, height: 540)
        .onAppear { loadExisting() }
    }

    // MARK: - Helpers

    private var canSave: Bool {
        if action.type == .keyPress { return action.keyCode != nil }
        if action.type == .launchApp || action.type == .activateApp {
            return !(action.bundleIdentifier ?? "").isEmpty
        }
        return true
    }

    private func loadExisting() {
        guard let m = existing else { return }
        name       = m.name
        trigger    = m.trigger
        action     = m.action
        actionType = m.action.type
        behavior   = m.behavior
    }

    private func save() {
        var m = existing ?? MIDIMapping(name: name, trigger: trigger, action: action)
        m.name     = name
        m.trigger  = trigger
        m.action   = action
        m.behavior = behavior
        onSave(m)
    }

    // MARK: - Learn Mode

    private func toggleLearn() {
        if isLearning {
            MIDIManager.shared.learnHandler = nil
            isLearning = false
            learnedLabel = "Touch a control…"
        } else {
            isLearning = true
            learnedLabel = "Touch a control…"
            MIDIManager.shared.learnHandler = { [self] event in
                applyLearnedEvent(event)
            }
        }
    }

    private func applyLearnedEvent(_ event: MIDIEvent) {
        isLearning = false
        learnedLabel = event.displayString

        switch event.kind {
        case .noteOn(let ch, let note, _):
            trigger = MIDITrigger(kind: .noteOn, sourceID: event.sourceID == 0 ? nil : event.sourceID,
                                  channel: ch, number: note)
        case .noteOff(let ch, let note, _):
            trigger = MIDITrigger(kind: .noteOff, sourceID: nil, channel: ch, number: note)
        case .controlChange(let ch, let cc, _):
            trigger = MIDITrigger(kind: .controlChange, sourceID: nil, channel: ch, number: cc)
        case .programChange(let ch, let prog):
            trigger = MIDITrigger(kind: .programChange, sourceID: nil, channel: ch, number: prog)
        case .pitchBend(let ch, _):
            trigger = MIDITrigger(kind: .pitchBend, sourceID: nil, channel: ch, number: nil)
        default:
            break
        }
    }
}

// MARK: - ActionParamsView

private struct ActionParamsView: View {
    @Binding var action: MIDIAction

    var body: some View {
        switch action.type {
        case .volumeUp, .volumeDown, .brightnessUp, .brightnessDown:
            LabeledRow("Step") {
                HStack {
                    Slider(value: Binding(
                        get:  { action.step ?? 0.05 },
                        set:  { action.step = $0 }
                    ), in: 0.01...0.25, step: 0.01)
                    Text("\(Int((action.step ?? 0.05) * 100))%")
                        .frame(width: 32, alignment: .trailing)
                        .font(.system(size: 11).monospacedDigit())
                }
            }

        case .keyPress:
            LabeledRow("Key") {
                KeyRecorderField(keyCode: Binding(
                    get:  { action.keyCode ?? 0 },
                    set:  { action.keyCode = $0 }
                ), modifiers: Binding(
                    get:  { CGEventFlags(rawValue: action.modifierFlags ?? 0) },
                    set:  { action.modifierFlags = $0.rawValue }
                ))
            }

        case .launchApp, .activateApp:
            LabeledRow("Bundle ID") {
                HStack {
                    TextField("com.apple.Safari", text: Binding(
                        get:  { action.bundleIdentifier ?? "" },
                        set:  { action.bundleIdentifier = $0 }
                    ))
                    .textFieldStyle(.roundedBorder)
                    Button("…") { pickApp() }
                        .controlSize(.small)
                }
            }

        default:
            EmptyView()
        }
    }

    private func pickApp() {
        let panel = NSOpenPanel()
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowedContentTypes = [.applicationBundle]
        panel.allowsMultipleSelection = false
        panel.message = "Choose an application"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let bundle = Bundle(url: url)
        action.bundleIdentifier = bundle?.bundleIdentifier ?? ""
    }
}

// MARK: - Small helper views

private struct LabeledRow<Content: View>: View {
    let label: String
    let content: () -> Content
    init(_ label: String, @ViewBuilder content: @escaping () -> Content) {
        self.label = label
        self.content = content
    }
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
                .font(.system(size: 11))
                .foregroundColor(.secondary)
                .frame(width: 80, alignment: .trailing)
            content()
        }
    }
}

private struct ChannelPicker: View {
    @Binding var selection: Int?
    var body: some View {
        Picker("", selection: $selection) {
            Text("Any").tag(Int?.none)
            ForEach(1...16, id: \.self) { Text("Ch \($0)").tag(Optional($0)) }
        }
        .labelsHidden()
        .frame(maxWidth: .infinity)
    }
}

private struct NumberOrAnyPicker: View {
    let label: String
    let range: ClosedRange<Int>
    @Binding var selection: Int?
    @State private var useAny = true
    @State private var value = 0

    var body: some View {
        HStack {
            Toggle("Any", isOn: $useAny)
                .toggleStyle(.checkbox)
                .onChange(of: useAny) { any in selection = any ? nil : value }
            if !useAny {
                Stepper("\(value)", value: $value, in: range)
                    .labelsHidden()
                    .onChange(of: value) { v in selection = v }
                Text("\(value)").frame(width: 28, alignment: .trailing)
                    .font(.system(size: 11).monospacedDigit())
            }
        }
        .onAppear {
            if let s = selection { useAny = false; value = s }
        }
    }
}

private struct RangeSliderRow: View {
    @Binding var range: ClosedRange<Int>
    @State private var lo: Double = 0
    @State private var hi: Double = 127

    var body: some View {
        HStack(spacing: 6) {
            Text("\(Int(lo))").frame(width: 24).font(.system(size: 10).monospacedDigit())
            Slider(value: $lo, in: 0...Double(hi), step: 1)
            Slider(value: $hi, in: Double(lo)...127, step: 1)
            Text("\(Int(hi))").frame(width: 24).font(.system(size: 10).monospacedDigit())
        }
        .onAppear { lo = Double(range.lowerBound); hi = Double(range.upperBound) }
        .onChange(of: lo) { v in range = Int(v)...Int(hi) }
        .onChange(of: hi) { v in range = Int(lo)...Int(v) }
    }
}

private struct KeyRecorderField: View {
    @Binding var keyCode: UInt16
    @Binding var modifiers: CGEventFlags

    var body: some View {
        HStack {
            Text(KeyNameHelper.name(for: keyCode, flags: modifiers))
                .font(.system(size: 12, design: .monospaced))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(RoundedRectangle(cornerRadius: 5).fill(Color(NSColor.controlColor)))
                .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color.secondary.opacity(0.4)))
            Text("(edit in code to record keys)")
                .font(.caption2)
                .foregroundColor(.secondary)
        }
    }
}
