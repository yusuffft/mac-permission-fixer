import Foundation

// T14: DemoDataProvider returns exactly 5 records covering all statuses

@MainActor
func runDemoTests() async {
    let provider = DemoDataProvider()
    let records = provider.loadRecords()

    assertEqual(records.count, 5, "T14a: DemoDataProvider returns exactly 5 records")

    let statuses = Set(records.map { $0.status })
    assert(statuses.contains(.broken),     "T14b: demo has a Broken record")
    assert(statuses.contains(.notSure),    "T14c: demo has a NotSure record")
    assert(statuses.contains(.appMissing), "T14d: demo has an AppMissing record")
    assert(statuses.contains(.off),        "T14e: demo has an Off record")
    assert(statuses.contains(.working),    "T14f: demo has a Working record")

    let brokenRecord = records.first { $0.status == .broken }
    assert(brokenRecord?.canRepair == true, "T14g: demo Broken record has canRepair=true")

    // T17: demo mode never runs the real reset tool or opens System Settings
    var opened: [URL] = []
    let demo = AppState(demo: true, openURL: { opened.append($0) })
    assert(demo.repairRunner is DemoRepairRunner, "T17a: demo mode uses the pretend repair")
    if let brokenRecord { await demo.repair(record: brokenRecord) }
    assertEqual(demo.repairResult, .success, "T17b: demo repair shows success")
    assert(opened.isEmpty, "T17c: demo repair does not open System Settings")

    // T18: real mode still uses the real tool, and opens Settings only after success
    assert(AppState(demo: false).repairRunner is LiveRepairRunner, "T18a: real mode uses the real repair")
    let fake = FakeRepairRunner()
    let live = AppState(demo: false, repairRunner: fake, openURL: { opened.append($0) })
    if let brokenRecord { await live.repair(record: brokenRecord) }
    assertEqual(fake.lastBundleID, "com.example.brokenapp", "T18b: real mode passes the chosen app to the repair")
    assertEqual(opened.count, 1, "T18c: real mode opens System Settings after success")
    fake.result = .toolFailed(1)
    if let brokenRecord { await live.repair(record: brokenRecord) }
    assertEqual(opened.count, 1, "T18d: failed repair does not open System Settings")

    // T26: DemoDataProvider.scan() returns records in Broken-first sort order
    let sortedScan = DemoDataProvider().scan()
    assert(!sortedScan.records.isEmpty, "T26a: DemoDataProvider.scan() returns non-empty records")
    let sortOrders = sortedScan.records.map { $0.status.sortOrder }
    let isSorted = zip(sortOrders, sortOrders.dropFirst()).allSatisfy { $0 <= $1 }
    assert(isSorted, "T26b: DemoDataProvider.scan() returns records in ascending sortOrder (Broken first)")

    // T27: openSystemSettings does not call openURL in demo mode; does call it in real mode
    var settingsOpened: [URL] = []
    let demoSettings = AppState(demo: true, openURL: { settingsOpened.append($0) })
    demoSettings.openSystemSettings(for: .screenCapture)
    assert(settingsOpened.isEmpty, "T27a: openSystemSettings does nothing in demo mode")

    var realOpened: [URL] = []
    let realSettings = AppState(demo: false, openURL: { realOpened.append($0) })
    realSettings.openSystemSettings(for: .screenCapture)
    assertEqual(realOpened.count, 1, "T27b: openSystemSettings opens the URL in real mode")
    assert(realOpened.first?.scheme == "x-apple.systempreferences", "T27c: opened URL has correct scheme")

    // T29: AppState.repair() with an invalid bundle ID sets repairResult to .invalidBundleID
    // and does NOT open System Settings (not a success).
    var urlsForInvalidRepair: [URL] = []
    let invalidFake = FakeRepairRunner()
    let liveForInvalid = AppState(demo: false, repairRunner: invalidFake, openURL: { urlsForInvalidRepair.append($0) })
    let invalidRecord = PermissionRecord(
        id: UUID(), service: .camera,
        appBundleID: "invalid-no-dot",   // fails isValidBundleID
        appName: "BadApp", appPath: nil,
        status: .broken, explanation: "test", canRepair: true
    )
    await liveForInvalid.repair(record: invalidRecord)
    assertEqual(liveForInvalid.repairResult, .invalidBundleID, "T29a: repair with invalid bundleID sets repairResult to .invalidBundleID")
    assert(urlsForInvalidRepair.isEmpty, "T29b: invalid bundleID repair does not open System Settings")

    // T30: PermissionStatus.accessibilityLabel strings are correct for all five statuses.
    // These are announced by VoiceOver on every row in the results list.
    assertEqual(PermissionStatus.broken.accessibilityLabel,     "Broken",     "T30a: broken accessibilityLabel")
    assertEqual(PermissionStatus.notSure.accessibilityLabel,    "Not Sure",   "T30b: notSure accessibilityLabel")
    assertEqual(PermissionStatus.appMissing.accessibilityLabel, "App Missing","T30c: appMissing accessibilityLabel")
    assertEqual(PermissionStatus.off.accessibilityLabel,        "Off",                                 "T30d: off accessibilityLabel")
    assertEqual(PermissionStatus.working.accessibilityLabel,    "Working",                             "T30e: working accessibilityLabel")

    // T25: scanAgain closes the fix sheet and clears the selected record
    let scanState = AppState(demo: true, dataProvider: DemoDataProvider(), openURL: { _ in })
    if let brokenRecord { scanState.openFixSheet(for: brokenRecord) }
    assert(scanState.showFixSheet == true, "T25a: fix sheet is open before scanAgain")
    assert(scanState.selectedRecord != nil, "T25b: selectedRecord is set before scanAgain")
    scanState.scanAgain()
    assert(scanState.showFixSheet == false, "T25c: scanAgain closes the fix sheet")
    assert(scanState.selectedRecord == nil, "T25d: scanAgain clears selectedRecord")
    assert(scanState.repairResult == nil, "T25e: scanAgain clears repairResult")

    // T33: same status is sorted by app name, so the order is stable
    func named(_ name: String) -> PermissionRecord {
        PermissionRecord(id: UUID(), service: .camera, appBundleID: "a.b", appName: name, appPath: nil, status: .off, explanation: "", canRepair: false)
    }
    assertEqual([named("Zoom"), named("arc"), named("OBS")].sortedForDisplay().map(\.appName), ["arc", "OBS", "Zoom"], "T33: same status sorts by name")

    // T34: the reset button is free again afterwards
    assertEqual(live.isRepairing, false, "T34: repair finishes")
}
