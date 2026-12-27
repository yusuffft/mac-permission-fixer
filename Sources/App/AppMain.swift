import SwiftUI

@main
struct MacPermissionFixerApp: App {
    @StateObject private var appState: AppState
    @AppStorage(Sounds.settingKey) private var soundEffects = true
    @AppStorage(Calm.settingKey) private var animations: Bool?

    init() {
        let state = AppState(demo: CommandLine.arguments.contains("--demo"))
        state.minimumScanTime = .milliseconds(1300)
        _appState = StateObject(wrappedValue: state)
    }

    var body: some Scene {
        Window("Mac Permission Fixer", id: "main") {
            RootView()
                .environmentObject(appState)
                .frame(minWidth: 740, minHeight: 670)
                .onAppear { appState.becameActive() }
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                    appState.becameActive()
                }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 860, height: 680)
        .commands {
            CommandGroup(before: .toolbar) {
                Button("Scan Again") { appState.scanAgain() }
                    .keyboardShortcut("r")
                    .disabled(!appState.canScan || appState.isScanning)
                Toggle("Animations", isOn: Binding(
                    get: { animations ?? !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion },
                    set: { animations = $0 }
                ))
                Toggle("Sound Effects", isOn: $soundEffects)
                Divider()
            }
        }
    }
}
