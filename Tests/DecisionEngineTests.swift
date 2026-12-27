import Foundation

// T4 (AppMissing): auth_value=2, app not found by resolver → appMissing
// T6 (unknown auth_value): auth_value=3 → notSure
// T12 (client_type=1): path-based entry → notSure, canRepair=false

func runDecisionEngineTests() {
    // Fake resolvers for testing
    let noAppResolver: (String) -> [String] = { _ in [] }
    let fakeAppResolver: (String) -> [String] = { _ in ["/Applications/TestApp.app"] }

    // T4: AppMissing — auth_value=2, no app found
    let rowT4 = TCCRow(
        service: "kTCCServiceScreenCapture",
        client: "com.test.missingapp",
        clientType: 0,
        authValue: 2,
        csreq: Data([0x01, 0x02, 0x03]),
        source: .user
    )
    let recordT4 = DecisionEngine.classify(
        row: rowT4,
        appPaths: noAppResolver,
        signatureChecker: { _, _ in .valid }
    )
    assert(recordT4 != nil, "T4: classify returns a record for AppMissing case")
    assertEqual(recordT4?.status, .appMissing, "T4: AppMissing status when app not found")
    assertEqual(recordT4?.canRepair, false, "T4: canRepair=false for AppMissing")
    assertEqual(recordT4?.appName, "com.test.missingapp", "T4: AppMissing uses bundleID as appName when app not found")

    // T6: NotSure — unknown auth_value (3)
    let rowT6 = TCCRow(
        service: "kTCCServiceCamera",
        client: "com.test.limited",
        clientType: 0,
        authValue: 3,
        csreq: nil,
        source: .user
    )
    let recordT6 = DecisionEngine.classify(
        row: rowT6,
        appPaths: fakeAppResolver,
        signatureChecker: { _, _ in .valid }
    )
    assertEqual(recordT6?.status, .notSure, "T6: auth_value=3 → NotSure")

    // T6b: auth_value=0 → Off
    let rowT6b = TCCRow(
        service: "kTCCServiceMicrophone",
        client: "com.test.denied",
        clientType: 0,
        authValue: 0,
        csreq: nil,
        source: .user
    )
    let recordT6b = DecisionEngine.classify(
        row: rowT6b,
        appPaths: fakeAppResolver,
        signatureChecker: { _, _ in .valid }
    )
    assertEqual(recordT6b?.status, .off, "T6b: auth_value=0 → Off")

    // T12: client_type=1 (absolute path) → NotSure, canRepair=false
    let rowT12 = TCCRow(
        service: "kTCCServiceAccessibility",
        client: "/usr/local/bin/somecli",
        clientType: 1,
        authValue: 2,
        csreq: nil,
        source: .user
    )
    // T12: programs recorded by file location are checked too, but never offered a reset
    func checkPath(_ authValue: Int, _ result: SignatureResult) -> PermissionRecord? {
        DecisionEngine.classify(row: rowT12.with(authValue: authValue, csreq: Data([1])),
                                appPaths: { _ in assert(false, "T12: a path must not be looked up as an app ID"); return [] },
                                signatureChecker: { path, _ in path == "/usr/local/bin/somecli" ? result : .error(0) })
    }
    assertEqual(checkPath(0, .valid)?.status, .off, "T12a: path entry turned off → Off")
    assertEqual(checkPath(2, .valid)?.status, .working, "T12b: path entry that matches → Working")
    assertEqual(checkPath(2, .broken)?.status, .broken, "T12c: path entry that does not match → Broken")
    assertEqual(checkPath(2, .broken)?.canRepair, false, "T12d: path entry is never reset")
    assertEqual(checkPath(2, .appNotFound)?.status, .appMissing, "T12e: path entry whose file is gone → App Missing")
    assertEqual(checkPath(2, .valid)?.appName, "somecli", "T12f: path entry shows the program's name")
    assertEqual(DecisionEngine.classify(row: rowT12, appPaths: fakeAppResolver, signatureChecker: { _, _ in .valid })?.status,
                .notSure, "T12g: path entry with no stored rule → Not Sure")

    // Extra: auth_value=2, valid signature → working
    let rowWorking = TCCRow(
        service: "kTCCServiceCamera",
        client: "com.test.workingapp",
        clientType: 0,
        authValue: 2,
        csreq: Data([0x01]),
        source: .user
    )
    let recordWorking = DecisionEngine.classify(
        row: rowWorking,
        appPaths: fakeAppResolver,
        signatureChecker: { _, _ in .valid }
    )
    assertEqual(recordWorking?.status, .working, "T_working: valid sig → working")
    assertEqual(recordWorking?.appName, "TestApp", "T16a: working app shows its real name")

    // Extra: auth_value=2, broken signature → broken, canRepair=true
    let rowBroken = TCCRow(
        service: "kTCCServiceScreenCapture",
        client: "com.test.brokenapp",
        clientType: 0,
        authValue: 2,
        csreq: Data([0x01]),
        source: .user
    )
    let recordBroken = DecisionEngine.classify(
        row: rowBroken,
        appPaths: fakeAppResolver,
        signatureChecker: { _, _ in .broken }
    )
    assertEqual(recordBroken?.status, .broken, "T_broken: broken sig → broken status")
    assertEqual(recordBroken?.canRepair, true, "T_broken: canRepair=true for broken")
    assertEqual(recordBroken?.appName, "TestApp", "T16b: broken app shows its real name")

    // T16c: name is right wherever the app is installed
    let nested = DecisionEngine.classify(
        row: rowWorking,
        appPaths: { _ in ["/System/Applications/Utilities/Disk Utility.app"] },
        signatureChecker: { _, _ in .valid }
    )
    assertEqual(nested?.appName, "Disk Utility", "T16c: nested app with a space shows its real name")
    let noRequirement = DecisionEngine.classify(row: rowT6b.with(authValue: 2), appPaths: fakeAppResolver)
    assertEqual(noRequirement?.appName, "TestApp", "T16d: not-sure app shows its real name")

    // T19: auth_value=1 → Off (same code path as 0, verify explicitly)
    let rowT19 = TCCRow(
        service: "kTCCServiceCamera",
        client: "com.test.unknown",
        clientType: 0,
        authValue: 1,
        csreq: nil,
        source: .user
    )
    let recordT19 = DecisionEngine.classify(
        row: rowT19,
        appPaths: fakeAppResolver,
        signatureChecker: { _, _ in .valid }
    )
    assertEqual(recordT19?.status, .off, "T19: auth_value=1 → Off")

    // T20: empty client field → classify returns nil
    let rowT20 = TCCRow(
        service: "kTCCServiceCamera",
        client: "",
        clientType: 0,
        authValue: 2,
        csreq: nil,
        source: .user
    )
    let recordT20 = DecisionEngine.classify(
        row: rowT20,
        appPaths: fakeAppResolver,
        signatureChecker: { _, _ in .valid }
    )
    assert(recordT20 == nil, "T20: empty client → nil (skipped)")

    // T21: auth_value=2, app found, csreq=nil → notSure (no requirement stored)
    let rowT21 = TCCRow(
        service: "kTCCServiceCamera",
        client: "com.test.nocsreq",
        clientType: 0,
        authValue: 2,
        csreq: nil,
        source: .user
    )
    let recordT21 = DecisionEngine.classify(
        row: rowT21,
        appPaths: fakeAppResolver,
        signatureChecker: { _, _ in .valid }
    )
    assertEqual(recordT21?.status, .notSure, "T21: auth_value=2, csreq=nil → notSure")
    assertEqual(recordT21?.canRepair, false, "T21: canRepair=false when csreq is nil")

    // T22: signatureChecker returns .noRequirement → notSure
    let rowT22 = TCCRow(
        service: "kTCCServiceCamera",
        client: "com.test.noreq",
        clientType: 0,
        authValue: 2,
        csreq: Data(),   // empty Data is non-nil so guard passes; checker returns .noRequirement
        source: .user
    )
    let recordT22 = DecisionEngine.classify(
        row: rowT22,
        appPaths: fakeAppResolver,
        signatureChecker: { _, _ in .noRequirement }
    )
    assertEqual(recordT22?.status, .notSure, "T22: signatureChecker .noRequirement → notSure")

    // T23: signatureChecker returns .error → notSure
    let rowT23 = TCCRow(
        service: "kTCCServiceCamera",
        client: "com.test.sigerr",
        clientType: 0,
        authValue: 2,
        csreq: Data([0x01]),
        source: .user
    )
    let recordT23 = DecisionEngine.classify(
        row: rowT23,
        appPaths: fakeAppResolver,
        signatureChecker: { _, _ in .error(-1) }
    )
    assertEqual(recordT23?.status, .notSure, "T23: signatureChecker .error → notSure")

    // T24: signatureChecker returns .appNotFound → appMissing
    let rowT24 = TCCRow(
        service: "kTCCServiceCamera",
        client: "com.test.moved",
        clientType: 0,
        authValue: 2,
        csreq: Data([0x01]),
        source: .user
    )
    let recordT24 = DecisionEngine.classify(
        row: rowT24,
        appPaths: fakeAppResolver,
        signatureChecker: { _, _ in .appNotFound }
    )
    assertEqual(recordT24?.status, .appMissing, "T24: signatureChecker .appNotFound → appMissing")
    assertEqual(recordT24?.canRepair, false, "T24: canRepair=false for appNotFound")
    assertEqual(recordT24?.appName, "TestApp", "T24: appNotFound uses display name from bundle path, not bundleID")

    // T28: negative auth_value → notSure (default case handles all unknown values)
    let rowT28 = TCCRow(
        service: "kTCCServiceCamera",
        client: "com.test.negapp",
        clientType: 0,
        authValue: -1,
        csreq: nil,
        source: .user
    )
    let recordT28 = DecisionEngine.classify(
        row: rowT28,
        appPaths: fakeAppResolver,
        signatureChecker: { _, _ in .valid }
    )
    assertEqual(recordT28?.status, .notSure, "T28: auth_value=-1 (negative/corrupt) → notSure via default case")
    assertEqual(recordT28?.canRepair, false, "T28b: canRepair=false for negative auth_value")

    // T31: several copies of the same app. Only agree -> verdict; disagree -> notSure.
    let copies = ["/Applications/TestApp.app", "/Users/me/Downloads/TestApp.app"]
    func check(_ results: [SignatureResult], row: TCCRow = rowBroken) -> PermissionRecord? {
        DecisionEngine.classify(row: row, appPaths: { _ in copies },
                                signatureChecker: { path, _ in results[copies.firstIndex(of: path)!] })
    }
    assertEqual(check([.broken, .valid])?.status, .notSure, "T31a: old copy broken, other copy fine → notSure")
    assertEqual(check([.valid, .broken])?.status, .notSure, "T31b: order does not matter")
    assertEqual(check([.broken, .valid])?.canRepair, false, "T31c: no reset is offered when copies disagree")
    assertEqual(check([.broken, .broken])?.status, .broken, "T31d: all copies broken → broken")
    assertEqual(check([.valid, .valid])?.status, .working, "T31e: all copies match → working")
    assertEqual(check([.appNotFound, .broken])?.status, .broken, "T31f: a copy that vanished is ignored")
    assertEqual(check([.appNotFound, .appNotFound])?.status, .appMissing, "T31g: every copy vanished → appMissing")

    // T32: a broken app with an unusual ID is shown, but no reset is offered
    let oddID = TCCRow(service: "kTCCServiceCamera", client: "nodot", clientType: 0, authValue: 2, csreq: Data([1]), source: .user)
    let oddRecord = DecisionEngine.classify(row: oddID, appPaths: fakeAppResolver, signatureChecker: { _, _ in .broken })
    assertEqual(oddRecord?.status, .broken, "T32a: unusual ID still shows as broken")
    assertEqual(oddRecord?.canRepair, false, "T32b: unusual ID never offers a reset")
}

private extension TCCRow {
    func with(authValue: Int, csreq newRule: Data? = nil) -> TCCRow {
        TCCRow(service: service, client: client, clientType: clientType, authValue: authValue, csreq: newRule ?? csreq, source: source)
    }
}
