import CoreMIDI
import SwiftUI

struct DeviceSelectorView: View {

    @ObservedObject private var midi = MIDIManager.shared
    @Binding var selectedSourceID: MIDIUniqueID?   // nil = all sources

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "pianokeys")
                .foregroundColor(.secondary)
                .font(.system(size: 12))

            Picker("", selection: $selectedSourceID) {
                Text("All Devices").tag(MIDIUniqueID?.none)
                ForEach(midi.sources) { source in
                    Text(source.name).tag(Optional(source.id))
                }
            }
            .labelsHidden()
            .controlSize(.small)
            .frame(maxWidth: .infinity)

            // Live activity dot
            ActivityDot()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color(NSColor.controlBackgroundColor))
    }
}

// MARK: - Activity Dot

private struct ActivityDot: View {
    @ObservedObject private var midi = MIDIManager.shared
    @State private var lit = false
    @State private var observer: NSObjectProtocol?

    var body: some View {
        Circle()
            .fill(lit ? Color.green : Color.secondary.opacity(0.3))
            .frame(width: 8, height: 8)
            .animation(.easeOut(duration: 0.12), value: lit)
            .onAppear {
                observer = NotificationCenter.default.addObserver(
                    forName: .midiEventReceived,
                    object: nil,
                    queue: .main
                ) { _ in
                    lit = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { lit = false }
                }
            }
            .onDisappear {
                if let o = observer { NotificationCenter.default.removeObserver(o) }
            }
    }
}
