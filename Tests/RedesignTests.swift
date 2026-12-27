import Foundation

// Returns whatever list it is given, like a Mac where the user has or has not approved the app yet.
struct FixedProvider: DataProvider {
    let records: [PermissionRecord]
    func scan() async -> ScanResult { ScanResult(records: records, warning: nil) }
}

@MainActor
func runRedesignTests() async {
    // T35: the dot picture depends only on the rule
    let one = Fingerprint(Data("one".utf8))
    assertEqual(one.dots.count, 64, "T35a: a fingerprint has 64 dots")
    assertEqual(one, Fingerprint(Data("one".utf8)), "T35b: the same rule gives the same picture")
    assert(one != Fingerprint(Data("two".utf8)), "T35c: a different rule gives a different picture")

    // T36: only broken permissions carry the two rules
    let saved = Data([1, 2, 3]), today = Data([4, 5, 6])
    func classify(_ result: SignatureResult) -> PermissionRecord? {
        DecisionEngine.classify(
            row: TCCRow(service: "kTCCServiceAccessibility", client: "com.test.app", clientType: 0, authValue: 2, csreq: saved, source: .system),
            appPaths: { _ in ["/Applications/Test.app"] },
            signatureChecker: { _, _ in result },
            currentRule: { _ in today }
        )
    }
    assertEqual(classify(.broken)?.savedRule, saved, "T36a: broken keeps the saved rule")
    assertEqual(classify(.broken)?.currentRule, today, "T36b: broken keeps the app's rule today")
    assertEqual(classify(.valid)?.savedRule, nil, "T36c: working keeps no rule")

    // T37: the app's rule today comes from the real signature
    let assets = ProcessInfo.processInfo.environment["TEST_ASSET_DIR"] ?? ""
    let stored = try? Data(contentsOf: URL(fileURLWithPath: "\(assets)/v1_csreq.bin"))
    assert(stored != nil, "T37a: the test rule exists")
    assertEqual(SignatureChecker.currentRule(appPath: "\(assets)/fake_app_v1"), stored, "T37b: an unchanged app has the saved rule")
    assert(SignatureChecker.currentRule(appPath: "\(assets)/fake_app_v2") != stored, "T37c: a changed app has another rule")
    assertEqual(SignatureChecker.currentRule(appPath: "/no/such/app"), nil, "T37d: a missing app has no rule")

    // T38: after a reset, the app is fixed only when macOS lists it as working
    guard let broken = DemoDataProvider().loadRecords().first(where: { $0.status == .broken }) else {
        return assert(false, "T38: demo has a broken app")
    }
    func afterReset(_ list: [PermissionRecord]) async -> AppState {
        let state = AppState(dataProvider: FixedProvider(records: list), repairRunner: FakeRepairRunner(), openURL: { _ in })
        state.openFixSheet(for: broken)
        await state.repair(record: broken)
        await state.recheckApproval()
        return state
    }
    assertEqual(await afterReset([]).approval, .notYet, "T38a: not in the list means not approved yet")
    assertEqual(await afterReset([broken]).approval, .notYet, "T38b: still broken is not fixed")
    let fixed = await afterReset([DemoDataProvider.approved(broken)])
    assertEqual(fixed.approval, .approved, "T38c: working means fixed")
    assertEqual(fixed.records.first?.status, .working, "T38d: the list behind the sheet is updated")

    // T39: nothing is checked before a successful reset
    let untouched = AppState(dataProvider: FixedProvider(records: [DemoDataProvider.approved(broken)]), openURL: { _ in })
    untouched.openFixSheet(for: broken)
    await untouched.recheckApproval()
    assertEqual(untouched.approval, .waiting, "T39: no reset, no approval")

    // T40: the switch in the demo works only in the demo, and only after the pretend reset
    let demo = AppState(demo: true, openURL: { _ in })
    demo.records = DemoDataProvider().scan().records
    guard let demoBroken = demo.records.first(where: { $0.status == .broken }) else {
        return assert(false, "T40: demo has a broken app")
    }
    demo.openFixSheet(for: demoBroken)
    demo.approveInDemo()
    assertEqual(demo.approval, .waiting, "T40a: the demo switch does nothing before the reset")
    await demo.repair(record: demoBroken)
    demo.approveInDemo()
    assertEqual(demo.approval, .approved, "T40b: the demo switch finishes the repair")
    assert(!demo.records.contains { $0.status == .broken }, "T40c: nothing is broken in the demo list afterwards")
    fixed.approval = .waiting
    fixed.approveInDemo()
    assertEqual(fixed.approval, .waiting, "T40d: the demo switch does nothing for real apps")

    // T41: closing the sheet after a reset refreshes the list
    let closed = AppState(dataProvider: FixedProvider(records: []), repairRunner: FakeRepairRunner(), openURL: { _ in })
    closed.records = [broken]
    closed.openFixSheet(for: broken)
    await closed.repair(record: broken)
    closed.closeFixSheet()
    assert(!closed.showFixSheet, "T41a: the sheet is closed")
    for _ in 0..<200 where !closed.records.isEmpty { try? await Task.sleep(for: .milliseconds(10)) }
    assert(closed.records.isEmpty, "T41b: the old broken entry is gone from the list")

    // T42: a scan fills the list and counts itself
    let scanned = AppState(dataProvider: FixedProvider(records: [broken]), openURL: { _ in })
    scanned.scan()
    assert(scanned.isScanning, "T42a: scanning starts at once")
    for _ in 0..<200 where scanned.isScanning { try? await Task.sleep(for: .milliseconds(10)) }
    assertEqual(scanned.scanCount, 1, "T42b: one finished scan")
    assertEqual(scanned.records.count, 1, "T42c: the list is filled")

    // T43: the app uses the page names that System Settings shows
    assertEqual(TCCService.accessibility.settingsPageName(onMacOS: 27), "Device Control and Data Access", "T43a: renamed in macOS 27")
    assertEqual(TCCService.accessibility.settingsPageName(onMacOS: 26), "Accessibility", "T43b: old name before macOS 27")
    assertEqual(TCCService.screenCapture.settingsPageName(onMacOS: 14), "Screen & System Audio Recording", "T43c: same page name since macOS 14")
    for service in [TCCService.allFiles, .listenEvent, .camera, .microphone] {
        assertEqual(service.settingsPageName(onMacOS: 27), service.displayName, "T43d: \(service.displayName) keeps its name")
    }
}
