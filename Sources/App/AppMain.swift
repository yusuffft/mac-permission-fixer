import SwiftUI

@main
struct MacPermissionFixerApp: App {
    @StateObject private var appState: AppState

    init() {
        let isDemo = CommandLine.arguments.contains("--demo")
        _appState = StateObject(wrappedValue: AppState(demo: isDemo))
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appState)
                .onAppear {
                    if !appState.isDemo { appState.checkFDA() }
                }
                .frame(minWidth: 700, minHeight: 540)
        }
        .windowStyle(.titleBar)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }
    }
}

struct ContentView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        Group {
            if appState.isDemo {
                ResultsView()
                    .onAppear { appState.scan() }
            } else if appState.hasFDA {
                ResultsView()
                    .onAppear {
                        if appState.records.isEmpty && !appState.isScanning {
                            appState.scan()
                        }
                    }
            } else {
                WelcomeView()
            }
        }
        .sheet(isPresented: $appState.showFixSheet) {
            if let record = appState.selectedRecord {
                FixView(record: record)
                    .environmentObject(appState)
            }
        }
    }
}
