import SwiftUI

struct MappingRowView: View {

    let mapping: MIDIMapping
    let onToggle: () -> Void
    let onEdit:   () -> Void

    var body: some View {
        HStack(spacing: 10) {
            // Enable toggle
            Toggle("", isOn: Binding(
                get:  { mapping.isEnabled },
                set:  { _ in onToggle() }
            ))
            .toggleStyle(.switch)
            .controlSize(.mini)
            .labelsHidden()

            // Trigger + action info
            VStack(alignment: .leading, spacing: 2) {
                Text(mapping.name.isEmpty ? mapping.action.displayString : mapping.name)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
                HStack(spacing: 4) {
                    Text(mapping.trigger.displayString)
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                    Image(systemName: "arrow.right")
                        .font(.system(size: 9))
                        .foregroundColor(.secondary)
                    Text(mapping.action.displayString)
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                }
                .lineLimit(1)
            }

            Spacer()

            // Edit button
            Button { onEdit() } label: {
                Image(systemName: "pencil")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 4)
        .opacity(mapping.isEnabled ? 1 : 0.45)
    }
}
