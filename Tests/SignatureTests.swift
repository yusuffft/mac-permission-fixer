import Foundation
import Security

// T1: A valid ad-hoc signed binary + its own csreq → .valid
// T2: A modified binary checked against original csreq → .broken
// T3: NULL csreq blob → .noRequirement
// T4: Path that does not exist → .appNotFound

func runSignatureTests() {
    // These tests depend on files created by test.sh:
    //   $TMPDIR/test_runner_assets/fake_app_v1  (signed v1)
    //   $TMPDIR/test_runner_assets/fake_app_v2  (signed v2)
    //   $TMPDIR/test_runner_assets/v1_csreq.bin (csreq blob extracted from v1)

    let assetDir = ProcessInfo.processInfo.environment["TEST_ASSET_DIR"] ?? ""

    guard !assetDir.isEmpty else {
        print("SKIP: SignatureTests — TEST_ASSET_DIR not set")
        return
    }

    let v1Path   = assetDir + "/fake_app_v1"
    let v2Path   = assetDir + "/fake_app_v2"
    let csreqPath = assetDir + "/v1_csreq.bin"

    // Load csreq blob
    let csreqData = try? Data(contentsOf: URL(fileURLWithPath: csreqPath))

    // T1: v1 binary + v1 csreq → valid
    if let data = csreqData {
        let result = SignatureChecker.check(appPath: v1Path, csreqData: data)
        assertEqual(result, .valid, "T1: valid ad-hoc binary matches its own csreq")
    } else {
        print("FAIL: T1 — could not load \(csreqPath)")
        testsFailed += 1
    }

    // T2: v2 binary + v1 csreq → broken
    if let data = csreqData {
        let result = SignatureChecker.check(appPath: v2Path, csreqData: data)
        assertEqual(result, .broken, "T2: modified binary fails csreq check → broken")
    } else {
        print("FAIL: T2 — could not load \(csreqPath)")
        testsFailed += 1
    }

    // T3: NULL csreq → noRequirement
    let result3 = SignatureChecker.check(appPath: v1Path, csreqData: nil)
    assertEqual(result3, .noRequirement, "T3: nil csreq → noRequirement")

    // T4: bad path → appNotFound
    let result4 = SignatureChecker.check(appPath: "/no/such/path/doesnotexist", csreqData: csreqData)
    assertEqual(result4, .appNotFound, "T4: nonexistent path → appNotFound")
}
