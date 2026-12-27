import SwiftUI

struct WelcomeView: View {
    @EnvironmentObject var appState: AppState
    @State private var checkRanButFailed = false

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            // Icon + title
            VStack(spacing: 16) {
                ZStack {
                    RoundedRectangle(cornerRadius: 20)
                        .fill(LinearGradient(
                            colors: [Color(red: 0.18, green: 0.46, blue: 0.95),
                                     Color(red: 0.38, green: 0.26, blue: 0.84)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ))
                        .frame(width: 80, height: 80)
                    Image(systemName: "lock.shield.fill")
                        .font(.system(size: 42))
                        .foregroundColor(.white)
                }

                VStack(spacing: 6) {
                    Text("Mac Permission Fixer")
                        .font(.largeTitle)
                        .fontWeight(.bold)
                    Text("Finds apps whose permissions have broken,\nexplains why, and helps you fix them.")
                        .font(.body)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer().frame(height: 20)

            // Instructions card
            VStack(alignment: .leading, spacing: 14) {
                Text("How to get started")
                    .font(.headline)
                    .padding(.bottom, 2)

                Divider()

                stepRow(
                    number: "1",
                    title: "Open Privacy & Security Settings",
                    detail: "Click the button below."
                )
                stepRow(
                    number: "2",
                    title: "Find Mac Permission Fixer in the list",
                    detail: "If it is not there, click + and choose it."
                )
                stepRow(
                    number: "3",
                    title: "Toggle it on",
                    detail: "macOS may ask to quit and reopen this app. Full Disk Access is only used to read the list of permissions."
                )
            }
            .padding(20)
            .background(Color(NSColor.controlBackgroundColor))
            .cornerRadius(12)
            .frame(maxWidth: 460)

            Spacer().frame(height: 16)

            // Buttons
            VStack(spacing: 10) {
                Button {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
                        NSWorkspace.shared.open(url)
                    }
                } label: {
                    HStack {
                        Image(systemName: "lock.shield")
                        Text("Open Privacy & Security Settings")
                    }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .accessibilityLabel("Open Privacy and Security Settings to grant Full Disk Access")

                Button("I turned it on. Check again") {
                    appState.checkFDA()
                    if !appState.hasFDA { checkRanButFailed = true }
                }
                .controlSize(.regular)
                .foregroundColor(.secondary)
                .accessibilityLabel("Check again if Full Disk Access was already granted")

                if checkRanButFailed && !appState.hasFDA {
                    HStack(spacing: 6) {
                        Image(systemName: "exclamationmark.circle")
                            .foregroundColor(.orange)
                            .accessibilityHidden(true)
                        Text("Full Disk Access is not on yet. If you just turned it on, quit this app and open it again.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, 4)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Full Disk Access is not on yet. If you just turned it on, quit this app and open it again.")
                }
            }

            Spacer()
        }
        .padding(.horizontal, 40)
        .padding(.vertical, 28)
        .frame(minWidth: 620, minHeight: 540)
    }

    @ViewBuilder
    private func stepRow(number: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(number)
                .font(.caption)
                .fontWeight(.bold)
                .foregroundColor(.white)
                .frame(width: 22, height: 22)
                .background(Color.accentColor)
                .clipShape(Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.callout)
                    .fontWeight(.medium)
                Text(detail)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(nil)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Step \(number): \(title). \(detail)")
    }
}
