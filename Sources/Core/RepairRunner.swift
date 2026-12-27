import Foundation

protocol RepairRunnerProtocol: Sendable {
    func reset(service: TCCService, bundleID: String) -> RepairResult
}

enum RepairResult: Equatable {
    case success
    case invalidBundleID
    case toolFailed(Int32)
}

// Validates a bundle ID before passing it to tccutil to prevent injection.
// Valid: non-empty, starts with alnum, contains only ASCII letters, digits, ".", "-" and "_", has ≥1 dot,
// does not end with a dot, no consecutive dots, ≤155 chars.
func isValidBundleID(_ id: String) -> Bool {
    guard !id.isEmpty, id.count <= 155 else { return false }
    func isPlain(_ c: Character) -> Bool { c.isASCII && (c.isLetter || c.isNumber) }
    guard let first = id.first, isPlain(first) else { return false }
    guard id.allSatisfy({ isPlain($0) || ".-_".contains($0) }) else { return false }
    guard id.contains(".") else { return false }
    guard !id.hasSuffix(".") else { return false }
    guard !id.contains("..") else { return false }
    return true
}

struct LiveRepairRunner: RepairRunnerProtocol {
    func reset(service: TCCService, bundleID: String) -> RepairResult {
        guard isValidBundleID(bundleID) else { return .invalidBundleID }

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/tccutil")
        proc.arguments = ["reset", service.tccutilName, bundleID]
        do {
            try proc.run()
            proc.waitUntilExit()
            let code = proc.terminationStatus
            return code == 0 ? .success : .toolFailed(code)
        } catch {
            return .toolFailed(-1)
        }
    }
}

// Used in demo mode: pretends to succeed and never starts a process.
struct DemoRepairRunner: RepairRunnerProtocol {
    func reset(service: TCCService, bundleID: String) -> RepairResult { .success }
}

// Used in tests: records the call and returns a preset result.
final class FakeRepairRunner: RepairRunnerProtocol, @unchecked Sendable {
    var lastService: TCCService?
    var lastBundleID: String?
    var result: RepairResult = .success

    func reset(service: TCCService, bundleID: String) -> RepairResult {
        guard isValidBundleID(bundleID) else { return .invalidBundleID }
        lastService = service
        lastBundleID = bundleID
        return result
    }
}
