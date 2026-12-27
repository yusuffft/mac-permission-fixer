import SwiftUI

struct WelcomeView: View {
    @EnvironmentObject var appState: AppState
    @State private var checkedInVain = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Headline(text: "One switch first.", size: 60)

            Text("Mac Permission Fixer needs Full Disk Access to read the list of permissions. It uses it for nothing else, and never goes online.")
                .font(.system(size: 16))
                .foregroundStyle(Color.softInk)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 500, alignment: .leading)
                .padding(.top, 14)
                .riseIn(0.18)

            Button {
                appState.openSystemSettings(for: .allFiles)
            } label: {
                SettingsPicture(title: "Full Disk Access", appName: "Mac Permission Fixer") {
                    Image(nsImage: NSApplication.shared.applicationIconImage).resizable()
                } control: {
                    SwitchLesson()
                }
            }
            .buttonStyle(.plain)
            .frame(maxWidth: 500)
            .padding(.top, 30)
            .riseIn(0.26)
            .accessibilityLabel("Open System Settings and turn on Full Disk Access for Mac Permission Fixer")

            HStack(spacing: 10) {
                Button("Open System Settings") { appState.openSystemSettings(for: .allFiles) }
                    .buttonStyle(MainButtonStyle())
                    .keyboardShortcut(.defaultAction)
                Button("Check Again") {
                    appState.becameActive()
                    withAnimation(.rise) { checkedInVain = !appState.hasFDA }
                }
                .buttonStyle(QuietButtonStyle())
            }
            .padding(.top, 26)
            .riseIn(0.34)

            VStack(alignment: .leading, spacing: 5) {
                if checkedInVain {
                    Text("Not on yet. If you just turned it on, quit this app and open it again.")
                        .foregroundStyle(Color.ink)
                        .fontWeight(.medium)
                }
                Text("Not in the list? Click + and choose the app.")
                Text("Already on? Remove the app with \u{2212} and add it again. An update can break this approval too.")
            }
            .font(.system(size: 13))
            .foregroundStyle(Color.softInk)
            .padding(.top, 20)
            .riseIn(0.42)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(.horizontal, 64)
        .padding(.vertical, 40)
    }
}
