import SwiftUI

struct FixView: View {
    @EnvironmentObject var appState: AppState
    let record: PermissionRecord

    private var wasReset: Bool { appState.repairResult == .success }
    private var isFixed: Bool { wasReset && appState.approval == .approved }

    private var title: String {
        if isFixed { return "Now it works." }
        if wasReset { return "Allow it again." }
        if appState.repairResult != nil { return "That did not work." }
        switch record.status {
        case .broken:     return "Here is why."
        case .notSure:    return "Worth a look."
        case .appMissing: return "The app is gone."
        case .off:        return "It is turned off."
        case .working:    return "It works."
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            ViewThatFits(in: .vertical) {
                details
                ScrollView { details }
            }
            buttons
        }
        .frame(width: 560)
        .background(Color.paper, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.3), radius: 40, y: 20)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .onChange(of: appState.repairResult) { _, result in
            if result == .success { Sounds.play(.tick) }
        }
        .onChange(of: appState.approval) { _, approval in
            if approval == .approved { Sounds.play(.success) }
        }
    }

    // MARK: - Parts

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) {
                Headline(text: title, size: 34)
                Text("\(record.appName) · \(record.service.displayName)")
                    .font(.system(size: 14))
                    .foregroundStyle(Color.softInk)
            }
            Spacer()
            if isFixed {
                StatusBadge(status: .working).popIn(0.15)
            } else if !wasReset {
                StatusBadge(status: record.status).popIn(0.2)
            }
        }
        .padding(.horizontal, 28)
        .padding(.top, 26)
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 16) {
            switch appState.repairResult {
            case nil:             explanation
            case .success:        ApprovalStep(record: record)
            case .invalidBundleID: failure("\u{201c}\(record.appBundleID)\u{201d} is not a normal app ID, so it was not sent to the reset tool. Remove it in System Settings instead.")
            case .toolFailed(let code): failure("The reset tool failed (error \(code)). You can try it yourself in Terminal:", showsCommand: true)
            }
        }
        .font(.system(size: 14))
        .foregroundStyle(Color.ink)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 28)
        .padding(.top, 18)
        .padding(.bottom, 22)
    }

    @ViewBuilder
    private var explanation: some View {
        if let saved = record.savedRule, let current = record.currentRule, saved != current {
            SignatureComparison(saved: Fingerprint(saved), current: Fingerprint(current))
        }
        Text(record.explanation)
            .lineSpacing(2)
            .fixedSize(horizontal: false, vertical: true)
        GuideCard(title: guide.title, steps: guide.steps, command: record.canRepair ? command : nil)
    }

    private var command: String {
        "/usr/bin/tccutil reset \(record.service.tccutilName) \(record.appBundleID)"
    }

    private var guide: (title: String, steps: [String]) {
        switch record.status {
        case .broken where record.canRepair:
            return ("What Fix does", [
                appState.isDemo ? "Demo: nothing on your Mac will change." : nil,
                "Tells macOS to forget this approval.",
                "Opens System Settings so you can allow \(record.appName) again."
            ].compactMap { $0 })
        case .broken:
            return ("How to fix it yourself", [
                "This one cannot be reset with one click.",
                "In System Settings, select \(record.appName) and remove it with \u{2212}.",
                "Add it again with +, or open it and approve when macOS asks."
            ])
        case .notSure:
            return ("What you can do", [
                "Look at the entry for this app in System Settings.",
                "If the app does not work, turn it off and on. If that fails, remove it with \u{2212} and add it again."
            ])
        case .appMissing:
            return ("What you can do", [
                "If you no longer use this app, ignore this entry or remove it in System Settings.",
                "If you reinstall the app, it will ask for permission again."
            ])
        case .off:
            return ("About this permission", [
                "If you turned it off on purpose, everything is fine.",
                "If \(record.appName) needs \(record.service.displayName), turn it on in System Settings."
            ])
        case .working:
            return ("Nothing to do", ["If \(record.appName) still has a problem, the cause is something else."])
        }
    }

    private func failure(_ message: String, showsCommand: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(message, systemImage: "xmark.circle.fill")
                .symbolRenderingMode(.multicolor)
                .fixedSize(horizontal: false, vertical: true)
            if showsCommand { CommandText(command: command) }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    // MARK: - Buttons

    private var buttons: some View {
        HStack {
            // "Cancel" only makes sense while there is something to cancel.
            if !isFixed {
                Button(record.canRepair && appState.repairResult == nil ? "Cancel" : "Close") { close() }
                    .buttonStyle(QuietButtonStyle())
                    .keyboardShortcut(.cancelAction)
                    .disabled(appState.isRepairing)
            }
            Spacer()
            if isFixed {
                Button("Done") { close() }
                    .buttonStyle(MainButtonStyle())
                    .keyboardShortcut(.defaultAction)
            } else if wasReset {
                if !appState.isDemo {
                    Button(appState.isRechecking ? "Checking\u{2026}" : "Check Again") {
                        Task { await appState.recheckApproval() }
                    }
                    .buttonStyle(MainButtonStyle())
                    .keyboardShortcut(.defaultAction)
                    .disabled(appState.isRechecking)
                }
            } else if record.canRepair && appState.repairResult == nil {
                Button(appState.isRepairing ? "Fixing\u{2026}" : "Fix It") {
                    Task { await appState.repair(record: record) }
                }
                .buttonStyle(MainButtonStyle())
                .keyboardShortcut(.defaultAction)
                .disabled(appState.isRepairing)
                .accessibilityLabel("Fix permission for \(record.appName)")
            } else if record.status != .working {
                Button("Open System Settings") { appState.openSystemSettings(for: record.service) }
                    .buttonStyle(MainButtonStyle())
                    .disabled(appState.isDemo)
            }
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 18)
        .background(alignment: .top) { Rectangle().fill(Color.line).frame(height: 1) }
    }

    private func close() {
        appState.closeFixSheet()
    }
}

// MARK: - Signature comparison

// The app's ID as macOS saved it, next to the app's ID now. Different dots turn red.
struct SignatureComparison: View {
    let saved: Fingerprint
    let current: Fingerprint
    @Calm private var calm
    @State private var arrived = false
    @State private var compared = false
    @State private var stamped = false

    var body: some View {
        HStack(spacing: 26) {
            card("What macOS saved", DotGrid(dots: saved.dots, delay: 0.2))
                .rotationEffect(.degrees(-2.5))
                .offset(x: arrived || calm ? 0 : -330)
            card("The app today", DotGrid(dots: current.dots, comparedWith: compared || calm ? saved.dots : nil, delay: 0.3))
                .rotationEffect(.degrees(2.5))
                .offset(x: arrived || calm ? 0 : 330)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 212)
        .background(Color.switchGreen)
        .overlay(alignment: .bottom) {
            if stamped || calm {
                Text("No match")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 15)
                    .padding(.vertical, 8)
                    .background(Color(hex: 0xD92D23), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .rotationEffect(.degrees(-3))
                    .shadow(color: .black.opacity(0.25), radius: 8, y: 4)
                    .padding(.bottom, 13)
                    .transition(Stamp())
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .task { await play() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("The signature macOS saved does not match the app today.")
        .help("Each pattern is made from a signature. Red dots are different.")
    }

    private func card(_ title: String, _ dots: DotGrid) -> some View {
        VStack(spacing: 12) {
            Text(title).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(Color(hex: 0x151515))
            dots
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .background(.white, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        .shadow(color: Color(hex: 0x00320F).opacity(0.25), radius: 14, y: 8)
    }

    private func play() async {
        guard !calm else { return }
        withAnimation(.rise.delay(0.12)) { arrived = true }
        do {
            try await Task.sleep(for: .milliseconds(1000))
            compared = true
            try await Task.sleep(for: .milliseconds(480))
            withAnimation(.pop) { stamped = true }
            Sounds.play(.stamp)
        } catch {}   // the sheet was closed
    }
}

// MARK: - After the reset

struct ApprovalStep: View {
    @EnvironmentObject var appState: AppState
    let record: PermissionRecord

    private var isFixed: Bool { appState.approval == .approved }

    private var message: String {
        if isFixed {
            return appState.isDemo
                ? "That is the whole repair. This was a demo, so nothing on your Mac changed."
                : "macOS saved the app\u{2019}s new signature. \(record.appName) can use \(record.service.displayName) again."
        }
        if appState.isDemo { return "macOS forgot the old approval. Try it: turn the switch on." }
        if appState.approval == .notYet {
            return "Not allowed yet. In System Settings, turn on \(record.appName) under \(record.service.settingsPageName). If it is not in the list, open \(record.appName) and use the feature. macOS will ask you."
        }
        return "macOS forgot the old approval. In System Settings, turn on \(record.appName) under \(record.service.settingsPageName), then come back here."
    }

    var body: some View {
        Text(message)
            .lineSpacing(2)
            .fixedSize(horizontal: false, vertical: true)

        Group {
            if appState.isDemo || isFixed {
                picture {
                    StretchSwitch(title: "Allow \(record.appName)", isOn: Binding(
                        get: { isFixed },
                        set: { if $0 { appState.approveInDemo() } }
                    ), height: 28, showsTitle: false)
                    .allowsHitTesting(!isFixed)
                }
            } else {
                Button { appState.openSystemSettings(for: record.service) } label: {
                    picture { SwitchLesson(height: 28) }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Open System Settings")
            }
        }
        .padding(28)
        .frame(maxWidth: .infinity)
        .background(isFixed ? Color.switchGreen : Color.adaptive(0xE4E1DA, 0x0F0E0D), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .animation(.easeOut(duration: 0.3), value: isFixed)
        .riseIn(0.05)
    }

    private func picture(@ViewBuilder control: () -> some View) -> some View {
        SettingsPicture(title: record.service.settingsPageName, appName: record.appName,
                        icon: { AppIcon(record: record, size: 34) }, control: control)
            .frame(maxWidth: 400)
    }
}

// MARK: - Small pieces

private struct GuideCard: View {
    let title: String
    let steps: [String]
    let command: String?
    @State private var showCommand = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.system(size: 14, weight: .semibold))
            ForEach(steps, id: \.self) { step in
                HStack(alignment: .firstTextBaseline, spacing: 9) {
                    Circle().fill(Color.softInk).frame(width: 4, height: 4).offset(y: -3).accessibilityHidden(true)
                    Text(step).foregroundStyle(Color.softInk).fixedSize(horizontal: false, vertical: true)
                }
                .font(.system(size: 13))
            }
            if let command {
                Button(showCommand ? "Hide Terminal command" : "Show Terminal command") {
                    withAnimation(.easeOut(duration: 0.2)) { showCommand.toggle() }
                }
                .buttonStyle(.plain)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(Color.ink)
                .underline()
                if showCommand { CommandText(command: command) }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }
}

private struct CommandText: View {
    let command: String

    var body: some View {
        Text(command)
            .font(.system(size: 12, design: .monospaced))
            .foregroundStyle(Color.softInk)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel("Terminal command: \(command)")
    }
}
