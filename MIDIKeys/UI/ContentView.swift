import CoreMIDI
import SwiftUI

struct ContentView: View {

    @ObservedObject private var store = MappingStore.shared

    @State private var selectedSourceID: MIDIUniqueID? = nil
    @State private var showSettings  = false
    @State private var editingMapping: MIDIMapping? = nil   // nil = add new
    @State private var showEditor    = false
    @State private var accessibilityGranted = true  // optimistic; verified on appear

    // MARK: - Body

    var body: some View {
        VStack(spacing: 0) {

            // ── Accessibility banner ─────────────────────────────────────────
            if !accessibilityGranted {
                AccessibilityBanner()
                Divider()
            }

            // ── Device selector + activity dot ───────────────────────────────
            DeviceSelectorView(selectedSourceID: $selectedSourceID)
            Divider()

            // ── Mapping list ─────────────────────────────────────────────────
            if store.mappings.isEmpty {
                emptyState
            } else {
                List {
                    ForEach(store.mappings) { mapping in
                        MappingRowView(
                            mapping: mapping,
                            onToggle: { store.toggleEnabled(id: mapping.id) },
                            onEdit:   { editingMapping = mapping; showEditor = true }
                        )
                    }
                    .onDelete { store.delete(at: $0) }
                    .onMove   { store.move(fromOffsets: $0, toOffset: $1) }
                }
                .listStyle(.inset)
            }

            Divider()

            // ── Bottom toolbar ────────────────────────────────────────────────
            ToolbarView(
                onAdd: { editingMapping = nil; showEditor = true },
                onSettings: { showSettings = true }
            )
        }
        .frame(width: 400, height: 520)
        .sheet(isPresented: $showEditor) {
            MappingEditorView(
                existing: editingMapping,
                onSave: { mapping in
                    if editingMapping != nil { store.update(mapping) }
                    else                     { store.add(mapping) }
                    showEditor = false
                    editingMapping = nil
                },
                onCancel: {
                    showEditor = false
                    editingMapping = nil
                }
            )
        }
        .sheet(isPresented: $showSettings) {
            SettingsView(onClose: { showSettings = false })
        }
        .onAppear {
            accessibilityGranted = KeyboardActions.isAccessibilityGranted
        }
        .onReceive(NotificationCenter.default.publisher(for: NSPopover.didShowNotification)) { _ in
            DispatchQueue.main.async {
                accessibilityGranted = KeyboardActions.isAccessibilityGranted
            }
        }
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "pianokeys")
                .font(.system(size: 40))
                .foregroundColor(.secondary.opacity(0.5))
            Text("No mappings yet")
                .font(.title3)
                .foregroundColor(.secondary)
            Text("Tap **+** to map a MIDI control to a macOS action.")
                .font(.callout)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

}
