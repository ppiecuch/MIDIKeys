import SwiftUI

struct ToolbarView: View {

    let onAdd: () -> Void
    let onSettings: () -> Void

    @State private var showBuildInfo = false
    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        VStack(spacing: 0) {
            Divider()

            HStack(spacing: 0) {
                // KomSoft logo — inverted in dark mode
                Group {
                    if colorScheme == .dark {
                        Image("KomSoft")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .colorInvert()
                    } else {
                        Image("KomSoft")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                    }
                }
                .frame(maxHeight: .infinity)
                .padding(.vertical, 5)
                .padding(.leading, 8)

                // Version + build date (two lines)
                VStack(alignment: .leading, spacing: 1) {
                    Text("· v\(appVersion) (\(buildNumber))")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                    if !buildDate.isEmpty {
                        Text(buildDate)
                            .font(.system(size: 9))
                            .foregroundColor(.secondary.opacity(0.7))
                    }
                }
                .padding(.leading, 4)

                Spacer()

                // ℹ build info popover
                Button {
                    showBuildInfo.toggle()
                } label: {
                    Image(systemName: "info.circle")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .help("Build information")
                .padding(.trailing, 6)
                .popover(isPresented: $showBuildInfo, arrowEdge: .bottom) {
                    BuildInfoView()
                }

                // Settings
                Button(action: onSettings) {
                    Image(systemName: "hammer.circle")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .help("Settings")
                .padding(.trailing, 6)

                // Add mapping
                Button(action: onAdd) {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 14))
                        .foregroundColor(.accentColor)
                }
                .buttonStyle(.plain)
                .help("Add mapping")
                .padding(.trailing, 8)

                // Quit
                Button("Quit") {
                    NSApplication.shared.terminate(nil)
                }
                .controlSize(.small)
                .padding(.trailing, 8)
            }
            .frame(height: 32)
            .background(Color(NSColor.windowBackgroundColor))
        }
    }

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }

    private var buildNumber: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
    }

    private var buildDate: String {
        guard let url = Bundle.main.url(forResource: "buildtime", withExtension: "txt"),
              let raw = try? String(contentsOf: url, encoding: .utf8)
        else { return "" }
        return raw.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// MARK: - Build Info Popover

private struct BuildInfoView: View {

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Build Information")
                .font(.headline)
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 8)

            Divider()

            ScrollView {
                Text(buildInfo)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(.primary)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(width: 360, height: 260)
    }

    private var buildInfo: String {
        guard let url = Bundle.main.url(forResource: "buildinfo", withExtension: "txt"),
              let raw = try? String(contentsOf: url, encoding: .utf8)
        else { return "Build info not available.\n(Run a build first to generate it.)" }
        return raw.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

struct ToolbarView_Previews: PreviewProvider {
    static var previews: some View {
        ToolbarView(onAdd: {}, onSettings: {})
            .frame(width: 400)
    }
}
