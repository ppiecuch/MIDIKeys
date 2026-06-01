import SwiftUI

struct AccessibilityBanner: View {
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundColor(.orange)
            Text("Accessibility access needed for keyboard shortcuts")
                .font(.caption)
            Spacer()
            Button("Grant") { KeyboardActions.openAccessibilityPreferences() }
                .controlSize(.small)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(Color.orange.opacity(0.12))
    }
}
