import Foundation

// Simple test framework — no XCTest dependency.
var testsPassed = 0
var testsFailed = 0
var failedNames: [String] = []

func assert(_ condition: Bool, _ name: String, _ message: String = "") {
    if condition {
        print("PASS: \(name)")
        testsPassed += 1
    } else {
        let detail = message.isEmpty ? "" : " — \(message)"
        print("FAIL: \(name)\(detail)")
        testsFailed += 1
        failedNames.append(name)
    }
}

func assertEqual<T: Equatable>(_ a: T, _ b: T, _ name: String) {
    assert(a == b, name, "expected \(b), got \(a)")
}

@MainActor
func runAllTests() async {
    runSignatureTests()
    await runTCCReaderTests()
    runDecisionEngineTests()
    runRepairRunnerTests()
    await runDemoTests()
    await runRedesignTests()
}

@main
struct TestRunner {
    @MainActor static func main() async {
        await runAllTests()

        print("\n--- Results: \(testsPassed) passed, \(testsFailed) failed ---")
        if testsFailed > 0 {
            print("Failed tests: \(failedNames.joined(separator: ", "))")
            exit(1)
        } else {
            exit(0)
        }
    }
}
