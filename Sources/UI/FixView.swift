import SwiftUI

struct FixView: View {
    @EnvironmentObject var appState: AppState
    let record: PermissionRecord
    @State private var showCommand = false

    private var sheetTitle: String {
        if didSucceed { return "Permission Reset" }
        switch record.status {
        case .broken:     return "Fix Permission"
        case .notSure:    return "Check This Permission"
        case .appMissing: return "App Not Found"
        case .off:        return "Permission Is Off"
        case .working:    return "Permission Is Working"
        }
    }

    private var didSucceed: Bool {
        appState.repairResult == .success
    }

    // "Cancel" only makes sense while there is something to cancel.
    private var closeTitle: String {
        if didSucceed { return "Done" }
        return record.canRepair && appState.repairResult == nil ? "Cancel" : "Close"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(sheetTitle)
                            .font(.title2)
                            .fontWeight(.bold)
                        Text("\(record.appName) · \(record.service.displayName)")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    if !didSucceed { StatusBadge(status: record.status) }
                }

                Divider()

                // Explanation in plain English
                if !didSucceed {
                    Text(record.explanation)
                        .foregroundColor(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(24)

            // Guidance section (before repair)
            if appState.repairResult == nil {
                guidanceSection
                    .padding(.horizontal, 24)
            }

            // Result after repair
            if let result = appState.repairResult {
                resultSection(result: result)
                    .padding(.horizontal, 24)
            }

            Spacer(minLength: 16)

            Divider()

            // Buttons
            HStack {
                Button(closeTitle) {
                    appState.showFixSheet = false
                }
                .keyboardShortcut(.escape)
                .disabled(appState.isRepairing)

                Spacer()

                if record.canRepair && appState.repairResult == nil {
                    Button(appState.isRepairing ? "Resetting\u{2026}" : "Fix Permission") {
                        Task { await appState.repair(record: record) }
                    }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(appState.isRepairing)
                    .accessibilityLabel("Fix permission for \(record.appName)")
                } else if didSucceed {
                    Button("Scan Again") {
                        appState.scanAgain()
                    }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                } else if appState.repairResult != nil && !didSucceed {
                    // After a failed repair, offer System Settings as a manual fallback
                    Button("Open System Settings") {
                        appState.openSystemSettings(for: record.service)
                    }
                    .buttonStyle(.bordered)
                    .accessibilityLabel("Open System Settings to fix this permission manually")
                } else if !record.canRepair && record.status != .working {
                    Button("Open System Settings") {
                        appState.openSystemSettings(for: record.service)
                    }
                    .buttonStyle(.bordered)
                    .accessibilityLabel("Open System Settings to manage this permission")
                }
            }
            .padding(24)
        }
        .frame(width: 520)
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - Guidance by status

    @ViewBuilder
    private var guidanceSection: some View {
        switch record.status {
        case .broken where !record.canRepair:
            VStack(alignment: .leading, spacing: 8) {
                Label("How to fix it yourself", systemImage: "wrench.and.screwdriver")
                    .fontWeight(.semibold)
                VStack(alignment: .leading, spacing: 6) {
                    bulletRow("This one cannot be reset with one click.")
                    bulletRow("Open System Settings, select \(record.appName) and remove it with \u{2212}.")
                    bulletRow("Add it again with +, or open it and approve when macOS asks.")
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.orange.opacity(0.08))
            .cornerRadius(10)
            .padding(.bottom, 16)

        case .broken:
            VStack(alignment: .leading, spacing: 10) {
                Label("What Fix will do", systemImage: "wrench.and.screwdriver")
                    .fontWeight(.semibold)
                VStack(alignment: .leading, spacing: 6) {
                    if appState.isDemo {
                        bulletRow("Demo mode: nothing on your Mac will change.", color: .orange)
                    }
                    bulletRow("Tell macOS to forget this permission.")
                    bulletRow("Open System Settings so you can approve \(record.appName) again.")
                    bulletRow("If it is no longer in the list, open \(record.appName) and use the feature that needs it. macOS will ask you.")
                }

                DisclosureGroup(isExpanded: $showCommand) {
                    Text("/usr/bin/tccutil reset \(record.service.tccutilName) \(record.appBundleID)")
                        .font(.system(.caption, design: .monospaced))
                        .foregroundColor(.secondary)
                        .textSelection(.enabled)
                        .padding(.top, 4)
                        .accessibilityLabel("Terminal command: tccutil reset \(record.service.tccutilName) \(record.appBundleID)")
                } label: {
                    Text("Show terminal command")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.orange.opacity(0.08))
            .cornerRadius(10)
            .padding(.bottom, 16)

        case .appMissing:
            VStack(alignment: .leading, spacing: 8) {
                Label("What you can do", systemImage: "questionmark.circle")
                    .fontWeight(.semibold)
                VStack(alignment: .leading, spacing: 6) {
                    bulletRow("If you reinstalled this app, it will request permission again on its own.")
                    bulletRow("If you no longer use this app, you can ignore this entry.")
                    bulletRow("To clean it up: open System Settings \u{2192} Privacy & Security and remove the entry manually.")
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.purple.opacity(0.08))
            .cornerRadius(10)
            .padding(.bottom, 16)

        case .notSure:
            VStack(alignment: .leading, spacing: 8) {
                Label("What you can do", systemImage: "questionmark.circle")
                    .fontWeight(.semibold)
                VStack(alignment: .leading, spacing: 6) {
                    bulletRow("Open System Settings and look at the entry for this app.")
                    bulletRow("If the app is not working, turn it off and back on. If that fails, remove it with \u{2212} and add it again.")
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.orange.opacity(0.08))
            .cornerRadius(10)
            .padding(.bottom, 16)

        case .off:
            VStack(alignment: .leading, spacing: 8) {
                Label("About this permission", systemImage: "info.circle")
                    .fontWeight(.semibold)
                VStack(alignment: .leading, spacing: 6) {
                    bulletRow("If you want \(record.appName) to have \(record.service.displayName), open System Settings and turn it on.")
                    bulletRow("If you turned it off on purpose, everything is fine.")
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(NSColor.controlBackgroundColor))
            .cornerRadius(10)
            .padding(.bottom, 16)

        case .working:
            VStack(alignment: .leading, spacing: 8) {
                Label("No action needed", systemImage: "checkmark.circle")
                    .fontWeight(.semibold)
                    .foregroundColor(.green)
                bulletRow("This permission is working correctly.")
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.green.opacity(0.08))
            .cornerRadius(10)
            .padding(.bottom, 16)
        }
    }

    // MARK: - Result after repair

    @ViewBuilder
    private func resultSection(result: RepairResult) -> some View {
        switch result {
        case .success:
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundColor(.green)
                    .font(.title3)
                VStack(alignment: .leading, spacing: 2) {
                    Text(appState.isDemo ? "Demo: this is what success looks like." : "One more step.")
                        .fontWeight(.semibold)
                    Text(appState.isDemo
                         ? "Nothing on your Mac was changed."
                         : "Now approve \(record.appName) in System Settings, or open it and approve when macOS asks. Then scan again.")
                        .font(.callout)
                        .foregroundColor(.secondary)
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.green.opacity(0.1))
            .cornerRadius(10)
            .padding(.bottom, 16)
            .accessibilityElement(children: .combine)
            .accessibilityLabel(appState.isDemo
                ? "Demo success. Nothing changed."
                : "Permission reset successfully.")

        case .invalidBundleID:
            errorBox(
                icon: "xmark.circle.fill",
                message: "Could not reset: '\(record.appBundleID)' is not a normal app ID, so it was not sent to the reset tool. Remove it in System Settings instead."
            )

        case .toolFailed(let code):
            VStack(alignment: .leading, spacing: 8) {
                errorBox(
                    icon: "xmark.circle.fill",
                    message: "The reset tool failed (error \(code)). You can try it yourself in Terminal:"
                )
                Text("/usr/bin/tccutil reset \(record.service.tccutilName) \(record.appBundleID)")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundColor(.secondary)
                    .textSelection(.enabled)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(NSColor.controlBackgroundColor))
                    .cornerRadius(6)
            }
            .padding(.bottom, 16)
        }
    }

    // MARK: - Helpers

    @ViewBuilder
    private func bulletRow(_ text: String, color: Color = .secondary) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text("\u{2022}")
                .foregroundColor(.secondary)
                .accessibilityHidden(true)
            Text(text)
                .font(.callout)
                .foregroundColor(color)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private func errorBox(icon: String, message: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .foregroundColor(.red)
                .font(.title3)
                .accessibilityHidden(true)
            Text(message)
                .font(.callout)
                .foregroundColor(.primary)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.red.opacity(0.1))
        .cornerRadius(10)
        .padding(.bottom, 16)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Error: \(message)")
    }
}
