import Foundation

// T5: auth_value=0 or 1 rows → Off status
// T7: corrupt DB → graceful failure (no crash)
// T8: missing DB path → graceful failure (no crash)
// T13: merge — user DB row takes precedence over system DB row

func runTCCReaderTests() async {
    let assetDir = ProcessInfo.processInfo.environment["TEST_ASSET_DIR"] ?? ""

    guard !assetDir.isEmpty else {
        print("SKIP: TCCReaderTests — TEST_ASSET_DIR not set")
        return
    }

    let testDBPath = assetDir + "/test.db"

    // T5: Read the test DB; look for the denied row
    if let rows = try? TCCReader.read(path: testDBPath, source: .user) {
        let deniedRow = rows.first { $0.client == "com.test.denied" }
        assert(deniedRow != nil, "T5a: denied row present in test DB")
        if let row = deniedRow {
            assertEqual(row.authValue, 0, "T5a: auth_value=0 for denied row")
        }

        let unknownRow = rows.first { $0.client == "com.test.unknown" }
        assert(unknownRow != nil, "T5b: unknown row present in test DB")
        if let row = unknownRow {
            assertEqual(row.authValue, 1, "T5b: auth_value=1 for unknown row")
        }
    } else {
        print("FAIL: T5 — could not read \(testDBPath)")
        testsFailed += 1
    }

    // T7: Corrupt DB (not a valid SQLite file) → should throw, not crash
    let corruptPath = assetDir + "/corrupt.db"
    var caughtError = false
    do {
        _ = try TCCReader.read(path: corruptPath, source: .user)
    } catch {
        caughtError = true
    }
    assert(caughtError, "T7: corrupt DB throws TCCReaderError, does not crash")

    // T8: Missing DB path → throws
    var caughtMissing = false
    do {
        _ = try TCCReader.read(path: "/no/such/path/does-not-exist.db", source: .system)
    } catch {
        caughtMissing = true
    }
    assert(caughtMissing, "T8: missing DB path throws TCCReaderError")

    // T13: Merge — user row wins over system row for same (service, client) key
    let userDBPath  = assetDir + "/merge_user.db"
    let sysDBPath   = assetDir + "/merge_sys.db"

    let merged = TCCReader.readAll(userPath: userDBPath, systemPath: sysDBPath)
    let mergeRows = merged.rows.filter { $0.client == "com.test.mergeapp" }
    assertEqual(mergeRows.count, 1, "T13a: duplicate entry is merged into one")
    assert(mergeRows.first?.source == .user, "T13b: user DB row takes precedence over system DB row")
    assert(merged.unreadable.isEmpty, "T13c: two readable databases give no warning")

    // T15: unreadable databases must be reported, never shown as "no problems"
    let missing = "/no/such/path/does-not-exist.db"
    let partial = await LiveDataProvider(userPath: userDBPath, systemPath: missing).scan()
    assertEqual(partial.records.count, 1, "T15a: readable database still gives its records")
    assert(partial.warning != nil, "T15b: one unreadable database gives a warning")
    let failed = await LiveDataProvider(userPath: corruptPath, systemPath: missing).scan()
    assert(failed.records.isEmpty && failed.warning != nil, "T15c: both unreadable gives a warning, not an all-clear")
    assert(failed.warning != partial.warning, "T15d: total failure has its own message")
    assertEqual(partial.warning, "One of the two macOS permission lists could not be read, so some apps may be missing here.", "T15f: one-unreadable warning exact text")
    assertEqual(failed.warning, "The macOS permission lists could not be read. Check that Full Disk Access is on, then relaunch the app.", "T15g: both-unreadable warning exact text")
    assert(!TCCReader.canRead(path: corruptPath), "T15e: corrupt database does not count as readable")

    // T35: the whole scan on a real installed app: find it, check its signature, decide, sort
    let real = await LiveDataProvider(userPath: assetDir + "/real_app.db", systemPath: assetDir + "/merge_sys.db").scan()
    let calculator = real.records.filter { $0.appBundleID == "com.apple.calculator" }
    assertEqual(calculator.map(\.status), [.broken, .working], "T35a: wrong rule → broken first, own rule → working")
    assertEqual(calculator.first?.appName, "Calculator", "T35b: a real app is found and named")
    assertEqual(calculator.first?.canRepair, true, "T35c: a reset is offered for the broken one")

    // T36: macOS 27 hides the user list. That is a note, not an error.
    let hidden = await LiveDataProvider(userPath: missing, systemPath: sysDBPath).scan()
    assertEqual(hidden.records.count, 1, "T36a: the system list still gives its records")
    assert(hidden.userListHidden && hidden.warning == nil, "T36b: a user list that moved gives a note, not a warning")
    let damaged = await LiveDataProvider(userPath: corruptPath, systemPath: sysDBPath).scan()
    assert(!damaged.userListHidden && damaged.warning != nil, "T36c: a damaged user list is still a warning")
    assert(!failed.userListHidden && !partial.userListHidden, "T36d: other failures are never called hidden")
}
