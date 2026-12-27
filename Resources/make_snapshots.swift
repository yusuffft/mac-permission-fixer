// make_snapshots.swift — Renders each UI screen to PNG via NSWindow off-screen capture.
// Compiled by make_snapshots.sh WITHOUT AppMain.swift.
// NSApp.run() is required so that NSTableView / native controls render correctly.
import AppKit
import SwiftUI
import Foundation

// MARK: - Entry point

@main
struct SnapshotRunner {
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)

        // Task { @MainActor } is scheduled on the main run loop, so it fires after app.run() starts.
        Task { @MainActor in
            Capturer.run()
            app.terminate(nil)
        }

        app.run()
    }
}

// MARK: - Capturer

@MainActor
struct Capturer {
    static func run() {
        let dir = "snapshots"
        let docsDir = "docs"
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(atPath: docsDir, withIntermediateDirectories: true)

        // ── Welcome ───────────────────────────────────────────────
        let noFDA = emptyState()
        shot(WelcomeView().env(noFDA),        "\(dir)/welcome-light.png",      size: CGSize(width: 700, height: 560))
        shot(WelcomeView().env(noFDA).dark,   "\(dir)/welcome-dark.png",       size: CGSize(width: 700, height: 560))
        shot(WelcomeView().env(noFDA), "\(dir)/welcome-small.png",
             size: CGSize(width: 620, height: 540))
        shot(WelcomeView().env(noFDA),        "\(docsDir)/screenshot-welcome.png", size: CGSize(width: 700, height: 560))

        // ── Results – demo ────────────────────────────────────────
        let demo = loadedDemo()
        shot(ResultsView().env(demo),                            "\(dir)/results-demo-light.png")
        shot(ResultsView().env(demo).dark,                       "\(dir)/results-demo-dark.png")
        shot(ResultsView().env(demo),                            "\(docsDir)/screenshot-results.png",
             size: CGSize(width: 700, height: 460))

        // ── Results – loading ─────────────────────────────────────
        let loading = AppState(demo: true)
        loading.isScanning = true
        shot(ResultsView().env(loading),                         "\(dir)/results-loading.png")

        // ── Results – empty (no TCC entries at all) ──────────────
        let noIssues = AppState(demo: false)
        noIssues.hasFDA = true
        noIssues.isScanning = false
        shot(ResultsView().env(noIssues),                        "\(dir)/results-empty-noissues.png")

        // ── Results – all clean (only working/off, hidden by default) ─
        let allClean = AppState(demo: false)
        allClean.hasFDA = true
        allClean.isScanning = false
        allClean.records = [workingRecord(), offRecord()]
        shot(ResultsView().env(allClean),                        "\(dir)/results-empty-allclean.png")

        // ── Results – warning ─────────────────────────────────────
        let partial = loadedDemo()
        partial.scanWarning = "One of the two macOS permission lists could not be read, so some apps may be missing here."
        shot(ResultsView().env(partial),                         "\(dir)/results-warning.png")

        // ── Results – unreadable error (both DBs failed, no records) ─
        let unreadable = AppState(demo: false)
        unreadable.hasFDA = true
        unreadable.isScanning = false
        unreadable.records = []
        unreadable.scanWarning = "The macOS permission lists could not be read. Check that Full Disk Access is on, then relaunch the app."
        shot(ResultsView().env(unreadable),                      "\(dir)/results-error-unreadable.png")

        // ── Fix – broken ──────────────────────────────────────────
        let brk = loadedDemo()
        shot(fix(brk, brokenRecord()),                           "\(dir)/fix-broken-before-light.png",
             size: CGSize(width: 520, height: 500))
        shot(fix(brk, brokenRecord()).dark,                      "\(dir)/fix-broken-before-dark.png",
             size: CGSize(width: 520, height: 500))
        shot(fix(brk, brokenRecord()),                           "\(docsDir)/screenshot-fix.png",
             size: CGSize(width: 520, height: 500))

        // ── Fix – broken success ──────────────────────────────────
        let succ = loadedDemo(); succ.repairResult = .success
        shot(fix(succ, brokenRecord()),                          "\(dir)/fix-broken-success.png",
             size: CGSize(width: 520, height: 500))

        // ── Fix – broken tool failed ──────────────────────────────
        let fail = loadedDemo(); fail.repairResult = .toolFailed(1)
        shot(fix(fail, brokenRecord()),                          "\(dir)/fix-broken-failed.png",
             size: CGSize(width: 520, height: 500))

        // ── Fix – broken invalid bundle ID ────────────────────────
        let invalidID = AppState(demo: false); invalidID.repairResult = .invalidBundleID
        shot(fix(invalidID, invalidIDRecord()),                  "\(dir)/fix-broken-invalidid.png",
             size: CGSize(width: 520, height: 500))

        // ── Fix – not sure, app missing, off, working ─────────────
        let plain = AppState(demo: false)
        shot(fix(plain, notSureRecord()),  "\(dir)/fix-notsure.png",  size: CGSize(width: 520, height: 500))
        shot(fix(plain, missingRecord()), "\(dir)/fix-appmissing.png", size: CGSize(width: 520, height: 500))
        shot(fix(plain, offRecord()),      "\(dir)/fix-off.png",      size: CGSize(width: 520, height: 500))
        shot(fix(plain, workingRecord()),  "\(dir)/fix-working.png",  size: CGSize(width: 520, height: 500))

        print("Done.")
    }

    // MARK: - Window-based render

    static func shot<V: View>(_ view: V, _ path: String, size: CGSize = CGSize(width: 700, height: 500)) {
        let isDark = path.contains("-dark")
        // Provide an explicit window-background colour so text is visible in both modes.
        // Off-screen NSHostingControllers don't always propagate appearance to SwiftUI
        // color resolution, so we force a matching solid background here.
        let bgColor: Color = isDark
            ? Color(red: 0.133, green: 0.133, blue: 0.133)  // ≈ NSColor.windowBackgroundColor dark
            : Color(red: 0.957, green: 0.957, blue: 0.957)  // ≈ NSColor.windowBackgroundColor light
        let hostingController = NSHostingController(rootView:
            view
                .frame(width: size.width, height: size.height)
                .background(bgColor)
        )

        let offScreen = NSRect(x: -size.width - 50, y: -size.height - 50,
                               width: size.width, height: size.height)
        let window = NSWindow(
            contentRect: offScreen,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        // Set appearance BEFORE attaching the controller so the view hierarchy
        // inherits the correct dark/light appearance from the start.
        let targetAppearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
        window.appearance = targetAppearance
        hostingController.view.appearance = targetAppearance
        window.contentViewController = hostingController
        window.makeKeyAndOrderFront(nil)

        // Process events so SwiftUI has a chance to do its layout passes
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.25))

        // Capture
        guard let view = window.contentView,
              let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else {
            print("WARNING: could not create bitmap for \(path)")
            window.close()
            return
        }
        view.cacheDisplay(in: view.bounds, to: bitmap)

        guard let png = bitmap.representation(using: .png, properties: [:]) else {
            print("WARNING: could not create PNG for \(path)")
            window.close()
            return
        }

        let url = URL(fileURLWithPath: path)
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                  withIntermediateDirectories: true)
        do {
            try png.write(to: url)
            print("  \(path)")
        } catch {
            print("WARNING: could not write \(path): \(error)")
        }
        window.close()
    }

    // MARK: - State helpers

    static func emptyState() -> AppState {
        let s = AppState(demo: false); s.hasFDA = false; return s
    }

    static func loadedDemo() -> AppState {
        let s = AppState(demo: true)
        s.records = DemoDataProvider().scan().records
        s.isScanning = false
        return s
    }

    static func fix(_ state: AppState, _ record: PermissionRecord) -> some View {
        FixView(record: record).environmentObject(state)
    }

    // MARK: - Sample records

    // Same records as demo mode, so screenshots always show the app's real wording.
    static func demoRecord(_ status: PermissionStatus) -> PermissionRecord {
        DemoDataProvider().loadRecords().first { $0.status == status }!
    }
    static func brokenRecord() -> PermissionRecord { demoRecord(.broken) }
    static func notSureRecord() -> PermissionRecord { demoRecord(.notSure) }
    static func missingRecord() -> PermissionRecord { demoRecord(.appMissing) }
    static func offRecord() -> PermissionRecord { demoRecord(.off) }
    static func workingRecord() -> PermissionRecord { demoRecord(.working) }

    static func invalidIDRecord() -> PermissionRecord {
        PermissionRecord(id: UUID(), service: .screenCapture,
            appBundleID: "invalid..id",   // consecutive dots — genuinely invalid
            appName: "BrokenApp", appPath: nil,
            status: .broken,
            explanation: brokenRecord().explanation,
            canRepair: true)
    }
}

// MARK: - View helpers

extension View {
    var dark: some View { environment(\.colorScheme, .dark).preferredColorScheme(.dark) }
    func env(_ state: AppState) -> some View { environmentObject(state) }
}
