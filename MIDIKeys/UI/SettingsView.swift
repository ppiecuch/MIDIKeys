import SwiftUI

struct SettingsView: View {

    @AppStorage("startAtLogin") private var startAtLogin = false

    var onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack {
                Text("Settings")
                    .font(.headline)
                Spacer()
                Button { onClose() } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
            .padding()

            Divider()

            // Options
            VStack(alignment: .leading, spacing: 12) {
                Toggle("Launch at login", isOn: $startAtLogin)
                    .toggleStyle(.checkbox)
                    .onChange(of: startAtLogin) { newValue in
                        LaunchAtLoginHelper.shared.setEnabled(newValue)
                    }
            }
            .padding()

            Divider()

            // Import / Export
            HStack(spacing: 12) {
                Text("Mappings")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                Spacer()
                Button("Import…") { importMappings() }
                    .controlSize(.small)
                Button("Export…") { exportMappings() }
                    .controlSize(.small)
            }
            .padding()

            Spacer()
        }
        .frame(width: 300, height: 200)
    }

    // MARK: - Import / Export

    private func importMappings() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let n = try MappingStore.shared.importFrom(url: url)
            print("[Settings] Imported \(n) mapping(s)")
        } catch {
            NSAlert(error: error).runModal()
        }
    }

    private func exportMappings() {
        do {
            let src = try MappingStore.shared.exportURL()
            let panel = NSSavePanel()
            panel.allowedContentTypes = [.json]
            panel.nameFieldStringValue = "MIDIKeys-mappings.json"
            guard panel.runModal() == .OK, let dst = panel.url else { return }
            try FileManager.default.copyItem(at: src, to: dst)
        } catch {
            NSAlert(error: error).runModal()
        }
    }
}
