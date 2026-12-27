import Foundation

// Turns one raw database row into a result the user can understand.
// Rule: never guess. Anything unexpected becomes "Not Sure".
struct DecisionEngine {
    // appPaths: every installed copy of the app, the one macOS prefers first.
    // Passed in, so this code needs no AppKit and tests can use made-up apps.
    static func classify(
        row: TCCRow,
        appPaths: (String) -> [String],
        signatureChecker: (String, Data?) -> SignatureResult = SignatureChecker.check,
        currentRule: (String) -> Data? = SignatureChecker.currentRule
    ) -> PermissionRecord? {

        // Only the six services we know about, and only rows that name an app.
        guard let service = TCCService(rawValue: row.service), !row.client.isEmpty else { return nil }
        let permission = service.displayName

        // client_type 0 is a bundle ID. Anything else is the file location of one program,
        // which can be checked in the same way but which tccutil cannot reset.
        let isBundleID = row.clientType == 0
        let bundleID = row.client
        let paths = isBundleID ? appPaths(bundleID) : [row.client]
        let name = paths.first.map { displayName(forAppAt: $0) } ?? bundleID

        func record(_ status: PermissionStatus, _ explanation: String) -> PermissionRecord {
            PermissionRecord(
                id: UUID(),
                service: service,
                appBundleID: bundleID,
                appName: name,
                appPath: paths.first,
                status: status,
                explanation: explanation,
                // An unusual ID is never sent to the reset tool, so do not offer the button.
                canRepair: status == .broken && isBundleID && isValidBundleID(bundleID),
                savedRule: status == .broken ? row.csreq : nil,
                currentRule: status == .broken ? paths.first.flatMap(currentRule) : nil
            )
        }

        switch row.authValue {
        case 0, 1:
            return record(.off, "\(name) has \(permission) turned off. It was either denied or never approved.")
        case 2:
            break
        default:
            return record(.notSure, "\(name) has an unusual \(permission) state (value \(row.authValue)). Check System Settings.")
        }

        // Turned on. Compare every copy with the rule macOS stored. Copies that vanished do not count.
        let results = paths
            .map { signatureChecker($0, row.csreq) }
            .filter { $0 != .appNotFound }
            .map { row.csreq == nil ? .noRequirement : $0 }  // no stored rule can never mean "Working"

        guard let first = results.first else {
            return record(.appMissing, "macOS has \(permission) turned on for \(name), but the app could not be found on this Mac. It was probably deleted or moved.")
        }
        guard results.allSatisfy({ $0 == first }) else {
            return record(.notSure, "There are \(results.count) copies of \(name) on this Mac and they do not all match what macOS recorded for \(permission). Delete the copies you do not use, then scan again.")
        }

        switch first {
        case .valid:
            return record(.working, "\(name) has \(permission) turned on, and its signature matches what macOS recorded. This permission should work.")
        case .broken:
            return record(.broken, "\(name) has \(permission) turned on, but its signature no longer matches what macOS recorded. This can happen after an update. Removing the old approval lets you approve it again.")
        case .noRequirement:
            return record(.notSure, "\(name) has \(permission) turned on, but macOS stored no signature to compare it with. If it does not work, turn it off and on in System Settings.")
        case .error, .appNotFound:
            return record(.notSure, "\(name) has \(permission) turned on, but its signature could not be checked. If it does not work, turn it off and on in System Settings.")
        }
    }

    // "/Applications/Spotify.app" -> "Spotify"
    private static func displayName(forAppAt path: String) -> String {
        URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
    }
}
