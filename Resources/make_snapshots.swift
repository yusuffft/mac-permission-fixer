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
    static let window = CGSize(width: 860, height: 680)
    static let smallest = CGSize(width: 740, height: 670)

    static func run() {
        NSApp.applicationIconImage = NSImage(contentsOfFile: ".build-cache/MacPermissionFixer.iconset/icon_256x256.png")

        // Pictures for the README
        shot(AppState(), "docs/screenshot-welcome.png")
        shot(demo(), "docs/screenshot-results.png")
        shot(demo(opened: .broken), "docs/screenshot-fix.png")

        // Every screen, light and dark
        for look in ["light", "dark"] {
            shot(AppState(), "snapshots/welcome-\(look).png")
            shot(scanning(), "snapshots/scanning-\(look).png")
            shot(demo(), "snapshots/results-\(look).png")
            shot(demo(opened: .broken), "snapshots/fix-\(look).png")
            shot(demo(opened: .broken, result: .success), "snapshots/fix-reset-\(look).png")
            shot(demo(opened: .broken, result: .success, approval: .approved), "snapshots/fix-works-\(look).png")
        }

        // The smallest window
        shot(AppState(), "snapshots/small-welcome.png", size: smallest)
        shot(demo(opened: .broken), "snapshots/small-fix.png", size: smallest)

        // Less common results
        shot(live([]), "snapshots/results-none.png")
        shot(live([record(.working), record(.off)]), "snapshots/results-nothing-broken.png")
        shot(live([], warning: ScanResult.warning(for: [.user, .system])), "snapshots/results-unreadable.png")
        let partial = live(DemoDataProvider().scan().records, warning: ScanResult.warning(for: [.user]))
        partial.userListHidden = true
        shot(partial, "snapshots/results-warnings.png")

        // Less common details
        shot(demo(opened: .notSure), "snapshots/fix-notsure.png")
        shot(demo(opened: .appMissing), "snapshots/fix-missing.png")
        shot(demo(opened: .off), "snapshots/fix-off.png")
        shot(demo(opened: .working), "snapshots/fix-working.png")
        shot(live([record(.broken)], opened: .broken, result: .toolFailed(1)), "snapshots/fix-failed.png")
        shot(live([record(.broken)], opened: .broken, result: .invalidBundleID), "snapshots/fix-invalid-id.png")
        shot(live([record(.broken)], opened: .broken, result: .success, approval: .notYet), "snapshots/fix-not-yet.png")

        print("Done.")
    }

    // MARK: - Window-based render

    static func shot(_ state: AppState, _ path: String, size: CGSize? = nil) {
        let size = size ?? window
        let isDark = path.contains("-dark")
        let hostingController = NSHostingController(rootView:
            RootView()
                .environmentObject(state)
                .environment(\.still, true)
                .environment(\.colorScheme, isDark ? .dark : .light)
                .frame(width: size.width, height: size.height)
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

        // Capture at 2x in plain sRGB, so the colours do not depend on this Mac's display
        guard let view = window.contentView,
              let raw = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width) * 2, pixelsHigh: Int(size.height) * 2,
                                         bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
              let bitmap = raw.retagging(with: .sRGB) else {
            print("WARNING: could not create bitmap for \(path)")
            window.close()
            return
        }
        bitmap.size = size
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

    // MARK: - States

    static func demo(opened status: PermissionStatus? = nil, result: RepairResult? = nil,
                     approval: AppState.Approval = .waiting) -> AppState {
        prepare(AppState(demo: true), DemoDataProvider().scan().records, status, result, approval)
    }

    static func live(_ records: [PermissionRecord], warning: String? = nil, opened status: PermissionStatus? = nil,
                     result: RepairResult? = nil, approval: AppState.Approval = .waiting) -> AppState {
        let state = prepare(AppState(), records, status, result, approval)
        state.hasFDA = true
        state.scanWarning = warning
        return state
    }

    private static func prepare(_ state: AppState, _ records: [PermissionRecord], _ status: PermissionStatus?,
                                _ result: RepairResult?, _ approval: AppState.Approval) -> AppState {
        state.records = records
        state.scanCount = 1
        if let status { state.openFixSheet(for: record(status)) }
        state.repairResult = result
        state.approval = approval
        return state
    }

    static func scanning() -> AppState {
        let state = AppState(demo: true)
        state.isScanning = true
        return state
    }

    // The demo records, so screenshots always show the app's real wording.
    static func record(_ status: PermissionStatus) -> PermissionRecord {
        DemoDataProvider().loadRecords().first { $0.status == status }!
    }
}
