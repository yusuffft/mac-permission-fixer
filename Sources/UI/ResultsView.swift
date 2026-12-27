import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct ResultsView: View {
    @EnvironmentObject var appState: AppState
    @State private var searchText = ""
    @State private var showAll = false
    @State private var selection: PermissionRecord.ID?
    @FocusState private var listFocused: Bool

    var filteredRecords: [PermissionRecord] {
        let base = showAll
            ? appState.records
            : appState.records.filter { $0.status != .working && $0.status != .off }
        if searchText.isEmpty { return base }
        return base.filter {
            $0.appName.localizedCaseInsensitiveContains(searchText) ||
            $0.appBundleID.localizedCaseInsensitiveContains(searchText) ||
            $0.service.displayName.localizedCaseInsensitiveContains(searchText)
        }
    }

    private var hiddenCount: Int {
        guard !showAll else { return 0 }
        return appState.records.filter { $0.status == .working || $0.status == .off }.count
    }

    var body: some View {
        VStack(spacing: 0) {
            headerBar
            Divider()
            toolbarBar
            Divider()

            if let warning = appState.scanWarning, !appState.records.isEmpty {
                warningBanner(warning)
                Divider()
            }

            if appState.userListHidden && !appState.isScanning {
                hiddenListNote
                Divider()
            }

            if appState.isScanning {
                loadingState
            } else if filteredRecords.isEmpty {
                emptyState
            } else {
                // Click a row, or choose one with the arrow keys and press Return.
                List(filteredRecords, selection: $selection) { record in
                    Button {
                        selection = record.id
                        appState.openFixSheet(for: record)
                    } label: {
                        PermissionRow(record: record)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(accessibilityLabel(for: record))
                    .accessibilityHint("Shows details and options")
                }
                .listStyle(.inset)
                .focused($listFocused)
                .onKeyPress(.return) {
                    guard let record = filteredRecords.first(where: { $0.id == selection }) else { return .ignored }
                    appState.openFixSheet(for: record)
                    return .handled
                }

                if hiddenCount > 0 && searchText.isEmpty {
                    Text("\(hiddenCount) working or off \(hiddenCount == 1 ? "entry" : "entries") hidden \u{2014} turn on \u{201c}Show all\u{201d} to see \(hiddenCount == 1 ? "it" : "them").")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityLabel("\(hiddenCount) \(hiddenCount == 1 ? "entry" : "entries") hidden. Toggle Show all to see \(hiddenCount == 1 ? "it" : "them").")
                }
            }
        }
    }

    // From the search box, Down or Return goes to the first result.
    private func moveToList() -> KeyPress.Result {
        guard let first = filteredRecords.first else { return .ignored }
        selection = first.id
        listFocused = true
        return .handled
    }

    // "1 broken, 5 checked"
    private var summary: String {
        let broken = appState.records.filter { $0.status == .broken }.count
        return "\(broken) broken, \(appState.records.count) checked"
    }

    // MARK: - Header

    private var headerBar: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Mac Permission Fixer")
                    .font(.headline)
                if appState.isDemo {
                    Text("Demo Mode")
                        .font(.caption)
                        .foregroundColor(.orange)
                }
            }

            Spacer()

            if appState.isScanning {
                ProgressView()
                    .controlSize(.small)
                    .padding(.trailing, 4)
                Text("Scanning\u{2026}")
                    .font(.caption)
                    .foregroundColor(.secondary)
            } else if !appState.records.isEmpty {
                Text(summary)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Button("Scan Again") {
                appState.scanAgain()
            }
            .controlSize(.small)
            .keyboardShortcut("r")
            .disabled(appState.isScanning)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color(NSColor.windowBackgroundColor))
    }

    // MARK: - Toolbar

    private var toolbarBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                    .accessibilityHidden(true)
                TextField("Search apps or permissions\u{2026}", text: $searchText)
                    .textFieldStyle(.plain)
                    .accessibilityLabel("Search")
                    .onKeyPress(.downArrow) { moveToList() }
                    .onSubmit { _ = moveToList() }
                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear search")
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(Color(NSColor.controlBackgroundColor))
            .cornerRadius(7)

            Toggle("Show all", isOn: $showAll)
                .toggleStyle(.switch)
                .controlSize(.small)
                .accessibilityLabel("Show working and off permissions too")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color(NSColor.windowBackgroundColor))
    }

    // MARK: - States

    @ViewBuilder
    private var loadingState: some View {
        VStack(spacing: 16) {
            Spacer()
            ProgressView()
                .controlSize(.large)
            Text("Checking permissions\u{2026}")
                .foregroundColor(.secondary)
            Spacer()
        }
        .accessibilityLabel("Scanning permissions, please wait")
    }

    @ViewBuilder
    private var emptyState: some View {
        if appState.records.isEmpty, let warning = appState.scanWarning {
            stateMessage(
                icon: "exclamationmark.triangle",
                color: .orange,
                title: "Could not check your permissions",
                detail: warning
            )
        } else if !searchText.isEmpty {
            stateMessage(
                icon: "magnifyingglass",
                color: .secondary,
                title: "No results",
                detail: "No apps match \"\(searchText)\". Try a different search."
            )
        } else if appState.records.isEmpty {
            stateMessage(
                icon: "tray",
                color: .secondary,
                title: "No permissions recorded",
                detail: "macOS has no entries for the permissions this app checks."
            )
        } else {
            stateMessage(
                icon: "checkmark.seal",
                color: .green,
                title: "No issues found",
                detail: "All checked apps have working or off permissions. Turn on \u{201c}Show all\u{201d} to see every entry."
            )
        }
    }

    private func stateMessage(icon: String, color: Color, title: String, detail: String) -> some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: icon)
                .font(.system(size: 44))
                .foregroundColor(color)
                .accessibilityHidden(true)
            Text(title)
                .font(.headline)
            Text(detail)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 380)
            Spacer()
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title). \(detail)")
    }

    private var hiddenListNote: some View {
        Label("Camera and Microphone are not checked. This version of macOS does not let apps read them.", systemImage: "info.circle")
            .font(.caption)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
    }

    private func warningBanner(_ warning: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundColor(.orange)
                .accessibilityHidden(true)
            Text(warning)
                .font(.caption)
                .foregroundColor(.primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color.orange.opacity(0.1))
        .accessibilityLabel("Warning: \(warning)")
    }

    private func accessibilityLabel(for record: PermissionRecord) -> String {
        "\(record.appName), \(record.service.displayName), \(record.status.accessibilityLabel)"
    }
}

// MARK: - Permission Row

struct PermissionRow: View {
    let record: PermissionRecord

    var body: some View {
        HStack(spacing: 12) {
            appIcon
            infoColumn
            Spacer()
            StatusBadge(status: record.status)
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundColor(Color(NSColor.tertiaryLabelColor))
                .accessibilityHidden(true)
        }
        .padding(.vertical, 5)
    }

    @ViewBuilder
    private var appIcon: some View {
        if let path = record.appPath {
            // Demo apps do not exist, so they get the standard app icon.
            let icon = FileManager.default.fileExists(atPath: path)
                ? NSWorkspace.shared.icon(forFile: path)
                : NSWorkspace.shared.icon(for: .applicationBundle)
            Image(nsImage: icon)
                .resizable()
                .interpolation(.high)
                .frame(width: 36, height: 36)
                .accessibilityHidden(true)
        } else {
            Image(systemName: "app.dashed")
                .font(.system(size: 24))
                .foregroundColor(.secondary)
                .frame(width: 36, height: 36)
                .accessibilityHidden(true)
        }
    }

    private var infoColumn: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(record.appName)
                .fontWeight(.medium)
                .lineLimit(1)
            Text(record.service.displayName)
                .font(.caption)
                .foregroundColor(.secondary)
            Text(record.explanation)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.tail)
        }
    }
}

