import SwiftUI

struct ResultsView: View {
    @EnvironmentObject var appState: AppState
    @AppStorage(Sounds.settingKey) private var soundEffects = true
    @State private var searchText = ""
    @State private var showAll = false
    @State private var selection: PermissionRecord.ID?
    @FocusState private var focus: Field?

    private enum Field { case search, list }

    private var visibleRecords: [PermissionRecord] {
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

    private var brokenCount: Int {
        appState.records.filter { $0.status == .broken }.count
    }

    private var hiddenCount: Int {
        guard !showAll else { return 0 }
        return appState.records.filter { $0.status == .working || $0.status == .off }.count
    }

    private var headline: String {
        if appState.records.isEmpty { return appState.scanWarning == nil ? "Nothing to check." : "Could not check." }
        return brokenCount == 0 ? "Nothing broken." : "\(brokenCount) broken."
    }

    private var summary: String {
        if appState.records.isEmpty {
            return appState.scanWarning ?? "macOS has no entries for the permissions this app checks."
        }
        return "\(appState.records.count) \(appState.records.count == 1 ? "permission" : "permissions") checked"
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            if !appState.records.isEmpty {
                controls
                notes
                if visibleRecords.isEmpty { emptyMessage } else { list }
                footer
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 40)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .id(appState.scanCount)   // every scan plays the entrance again
        .onChange(of: appState.scanCount) {
            selection = nil
            Sounds.play(.tick)
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                if appState.scanCount > 0 {
                    Headline(text: headline, size: 56, delay: 0.25)
                    Text(summary)
                        .font(.system(size: 15))
                        .foregroundStyle(Color.softInk)
                        .riseIn(0.35)
                }
            }
            Spacer(minLength: 16)
            HStack(spacing: 8) {
                if appState.isDemo {
                    Text("Demo")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color.adaptive(0xA84B00, 0xFFB340))
                        .padding(.horizontal, 10)
                        .help("These apps are made up. Nothing on your Mac changes.")
                }
                Button {
                    soundEffects.toggle()
                } label: {
                    Image(systemName: soundEffects ? "speaker.wave.2.fill" : "speaker.slash.fill").frame(width: 18)
                }
                .buttonStyle(QuietButtonStyle())
                .help(soundEffects ? "Turn sounds off" : "Turn sounds on")
                .accessibilityLabel(soundEffects ? "Turn sounds off" : "Turn sounds on")

                Button("Scan Again") { appState.scanAgain() }
                    .buttonStyle(QuietButtonStyle())
                    .disabled(appState.isScanning)
            }
        }
        .padding(.top, 50)
    }

    // MARK: - Search and filter

    private var controls: some View {
        HStack(spacing: 16) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(Color.softInk)
                    .accessibilityHidden(true)
                TextField("Search apps or permissions", text: $searchText)
                    .textFieldStyle(.plain)
                    .focused($focus, equals: .search)
                    .accessibilityLabel("Search")
                    .onKeyPress(.downArrow) { moveToList() }
                    .onSubmit { _ = moveToList() }
                if !searchText.isEmpty {
                    Button { searchText = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(Color.softInk)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear search")
                }
            }
            .font(.system(size: 14))
            .padding(.horizontal, 12)
            .frame(height: 36)
            .background(Color.ink.opacity(0.06), in: Capsule())
            .overlay(Capsule().strokeBorder(Color.ink.opacity(focus == .search ? 0.35 : 0), lineWidth: 1.5))

            StretchSwitch(title: "Show all", isOn: $showAll.animation(.rise), height: 22)
                .help("Also show working and off permissions")
        }
        .padding(.top, 22)
        .riseIn(0.38)
    }

    // From the search box, Down or Return goes to the first result.
    private func moveToList() -> KeyPress.Result {
        guard let first = visibleRecords.first else { return .ignored }
        selection = first.id
        focus = .list
        return .handled
    }

    @ViewBuilder
    private var notes: some View {
        if let warning = appState.scanWarning {
            note(warning, icon: "exclamationmark.triangle.fill", color: .adaptive(0xA84B00, 0xFFB340))
        }
        if appState.userListHidden {
            note("Camera and Microphone are not checked. This version of macOS does not let apps read them.", icon: "info.circle", color: .softInk)
        }
    }

    private func note(_ text: String, icon: String, color: Color) -> some View {
        Label(text, systemImage: icon)
            .font(.system(size: 12.5))
            .foregroundStyle(color)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 14)
            .riseIn(0.4)
    }

    // MARK: - List

    private var list: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(visibleRecords.enumerated()), id: \.element.id) { index, record in
                        PermissionRow(record: record, index: index, isSelected: selection == record.id && focus == .list) {
                            selection = record.id
                            appState.openFixSheet(for: record)
                        }
                    }
                }
                .padding(6)
                .cardStyle(radius: 20)
                .padding(.horizontal, 24)   // room for the shadow
                .padding(.top, 18)
                .padding(.bottom, 28)
            }
            .scrollBounceBehavior(.basedOnSize)
            .mask {   // rows and shadows fade out under the search box instead of being cut off
                VStack(spacing: 0) {
                    LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 18)
                    Color.black
                }
            }
            .padding(.horizontal, -24)
            .focusable()
            .focusEffectDisabled()
            .focused($focus, equals: .list)
            .onKeyPress(.downArrow) { move(1, proxy) }
            .onKeyPress(.upArrow) { move(-1, proxy) }
            .onKeyPress(.return) {
                guard let record = visibleRecords.first(where: { $0.id == selection }) else { return .ignored }
                appState.openFixSheet(for: record)
                return .handled
            }
        }
    }

    private func move(_ step: Int, _ proxy: ScrollViewProxy) -> KeyPress.Result {
        let records = visibleRecords
        guard !records.isEmpty else { return .ignored }
        let current = records.firstIndex { $0.id == selection }
        let next = current.map { min(max($0 + step, 0), records.count - 1) } ?? 0
        selection = records[next].id
        proxy.scrollTo(records[next].id)
        return .handled
    }

    private var emptyMessage: some View {
        VStack(spacing: 14) {
            if searchText.isEmpty {
                Image(systemName: "checkmark")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 84, height: 84)
                    .background(Color.switchGreen, in: Circle())
                    .popIn(0.45)
            }
            Text(searchText.isEmpty
                 ? "Every app that is turned on still matches."
                 : "No apps match \u{201c}\(searchText)\u{201d}.")
                .font(.system(size: 15))
                .foregroundStyle(Color.softInk)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var footer: some View {
        if hiddenCount > 0 && searchText.isEmpty {
            Text("\(hiddenCount) working or off \(hiddenCount == 1 ? "permission is" : "permissions are") hidden.")
                .font(.system(size: 12.5))
                .foregroundStyle(Color.softInk)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, 20)
                .riseIn(0.6)
        }
    }
}

// MARK: - Row

struct PermissionRow: View {
    let record: PermissionRecord
    let index: Int
    let isSelected: Bool
    let open: () -> Void
    @State private var hovering = false

    // Only the rows on the first screen arrive one by one. Rows further down are just there.
    private var delay: Double { index < 9 ? 0.42 + Double(index) * 0.06 : 0 }

    var body: some View {
        Button(action: open) {
            HStack(spacing: 14) {
                AppIcon(record: record)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 7) {
                        Text(record.appName).font(.system(size: 15, weight: .semibold)).foregroundStyle(Color.ink)
                        Text(record.service.displayName).font(.system(size: 13)).foregroundStyle(Color.softInk)
                    }
                    .lineLimit(1)
                    Text(record.explanation)
                        .font(.system(size: 12.5))
                        .foregroundStyle(Color.softInk)
                        .lineLimit(1)
                }
                Spacer(minLength: 12)
                StatusBadge(status: record.status).popIn(delay + 0.2)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.softInk)
                    .offset(x: hovering ? 3 : 0)
                    .opacity(hovering || isSelected ? 1 : 0.45)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 14)
            .frame(height: 66)
            .background(Color.ink.opacity(isSelected ? 0.09 : hovering ? 0.045 : 0), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(RowButtonStyle())
        .onHover { over in withAnimation(.easeOut(duration: 0.14)) { hovering = over } }
        .riseIn(delay)
        .accessibilityLabel("\(record.appName), \(record.service.displayName), \(record.status.accessibilityLabel)")
        .accessibilityHint("Shows details and options")
    }

    private struct RowButtonStyle: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .scaleEffect(configuration.isPressed ? 0.985 : 1)
                .animation(.spring(response: 0.2, dampingFraction: 0.7), value: configuration.isPressed)
                .onChange(of: configuration.isPressed) { _, isDown in
                    if isDown { Sounds.play(.press) }
                }
        }
    }
}
