import Foundation

// T9: empty bundle ID → invalidBundleID
// T10: injection attempt → invalidBundleID
// T11: valid ID → FakeRepairRunner records the call

func runRepairRunnerTests() {
    // T9: empty bundle ID
    assertEqual(isValidBundleID(""), false, "T9a: empty bundleID is invalid")

    // T9b: no dot
    assertEqual(isValidBundleID("nodot"), false, "T9b: bundleID without dot is invalid")

    // T9c: too long
    let longID = "com." + String(repeating: "a", count: 155)
    assertEqual(isValidBundleID(longID), false, "T9c: bundleID longer than 155 chars is invalid")

    // T10: injection attempts — semicolons, spaces, shell metacharacters
    assertEqual(isValidBundleID("com.test; rm -rf /"), false, "T10a: semicolon → invalid")
    assertEqual(isValidBundleID("com.test app"), false, "T10b: space → invalid")
    assertEqual(isValidBundleID("com.test&evil"), false, "T10c: ampersand → invalid")
    assertEqual(isValidBundleID("com.test|pipe"), false, "T10d: pipe → invalid")
    assertEqual(isValidBundleID(""), false, "T10e: empty → invalid")

    // T11: valid bundle ID with FakeRepairRunner
    let runner = FakeRepairRunner()
    runner.result = .success
    let result = runner.reset(service: .camera, bundleID: "com.example.myapp")
    assertEqual(result, .success, "T11a: FakeRepairRunner returns .success for valid ID")
    assertEqual(runner.lastService, .camera, "T11b: FakeRepairRunner records the service")
    assertEqual(runner.lastBundleID, "com.example.myapp", "T11c: FakeRepairRunner records the bundle ID")

    // T11d: valid IDs
    assertEqual(isValidBundleID("com.example.app"), true, "T11d: basic valid bundleID")
    assertEqual(isValidBundleID("io.github.example.MacPermissionFixer"), true, "T11e: bundleID with mixed case valid")
    assertEqual(isValidBundleID("com.test-app.foo"), true, "T11f: bundleID with hyphen valid")

    // T9d: starts with dot
    assertEqual(isValidBundleID(".com.test"), false, "T9d: starts with dot → invalid")

    // T9e: trailing dot
    assertEqual(isValidBundleID("com.test."), false, "T9e: trailing dot → invalid")
    assertEqual(isValidBundleID("c."), false, "T9f: single-char + trailing dot → invalid")

    // T9g: consecutive dots
    assertEqual(isValidBundleID("com..test"), false, "T9g: consecutive dots → invalid")
    assertEqual(isValidBundleID("com.test..app"), false, "T9h: consecutive dots mid-string → invalid")

    // T9i: some real apps use underscores, and they are harmless
    assertEqual(isValidBundleID("com.test_app.foo"), true, "T9i: underscore → valid")

    // T9j: letters outside plain ASCII, and anything that could look like an option
    assertEqual(isValidBundleID("com.\u{0645}\u{062B}\u{0627}\u{0644}.app"), false, "T9j: Arabic letters → invalid")
    assertEqual(isValidBundleID("com.\u{0430}pple.app"), false, "T9k: look-alike Cyrillic letter → invalid")
    assertEqual(isValidBundleID("-com.test.app"), false, "T9l: starts with a dash → invalid")
    assertEqual(isValidBundleID("com.test.app\n"), false, "T9m: line break → invalid")
}
