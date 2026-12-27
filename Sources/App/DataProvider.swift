import AppKit

struct ScanResult {
    let records: [PermissionRecord]
    let warning: String?   // set when part or all of the permission list was unreadable
    var userListHidden = false   // macOS 27 and later

    static func warning(for unreadable: [TCCSource]) -> String? {
        switch unreadable.count {
        case 0:  return nil
        case 1:  return "One of the two macOS permission lists could not be read, so some apps may be missing here."
        default: return "The macOS permission lists could not be read. Check that Full Disk Access is on, then relaunch the app."
        }
    }
}

protocol DataProvider: Sendable {
    func scan() async -> ScanResult
}

extension Array where Element == PermissionRecord {
    // Problems first, then by app name, so the order is the same on every scan.
    func sortedForDisplay() -> [PermissionRecord] {
        sorted {
            if $0.status.sortOrder != $1.status.sortOrder { return $0.status.sortOrder < $1.status.sortOrder }
            let names = $0.appName.localizedStandardCompare($1.appName)
            if names != .orderedSame { return names == .orderedAscending }
            return $0.service.displayName < $1.service.displayName
        }
    }
}

// Finds installed copies of an app. NSWorkspace must be used on the main thread.
@MainActor
enum AppLocator {
    static func paths(for bundleIDs: Set<String>) -> [String: [String]] {
        var found: [String: [String]] = [:]
        for id in bundleIDs {
            found[id] = NSWorkspace.shared.urlsForApplications(withBundleIdentifier: id).map(\.path)
        }
        return found
    }
}

struct LiveDataProvider: DataProvider {
    var userPath = TCCReader.userDBPath
    var systemPath = TCCReader.systemDBPath

    // Reading and signature checks run in the background; only the app lookup uses the main thread.
    func scan() async -> ScanResult {
        let result = TCCReader.readAll(userPath: userPath, systemPath: systemPath)
        let bundleIDs = Set(result.rows
            .filter { $0.clientType == 0 && !$0.client.isEmpty && TCCService(rawValue: $0.service) != nil }
            .map(\.client))
        let paths = await AppLocator.paths(for: bundleIDs)
        let records = result.rows
            .compactMap { DecisionEngine.classify(row: $0, appPaths: { paths[$0] ?? [] }) }
            .sortedForDisplay()
        return ScanResult(records: records, warning: ScanResult.warning(for: result.unreadable),
                          userListHidden: result.userListHidden)
    }
}

struct DemoDataProvider: DataProvider {
    // The same permission after the user has allowed the app again.
    static func approved(_ record: PermissionRecord) -> PermissionRecord {
        PermissionRecord(
            id: UUID(),
            service: record.service,
            appBundleID: record.appBundleID,
            appName: record.appName,
            appPath: record.appPath,
            status: .working,
            explanation: "\(record.appName) has \(record.service.displayName) turned on, and its signature matches what macOS recorded. This permission should work.",
            canRepair: false
        )
    }

    func scan() -> ScanResult {
        ScanResult(records: loadRecords().sortedForDisplay(), warning: nil)
    }

    func loadRecords() -> [PermissionRecord] {
        return [
            PermissionRecord(
                id: UUID(),
                service: .screenCapture,
                appBundleID: "com.example.framely",
                appName: "Framely",
                appPath: "/Applications/Framely.app",
                status: .broken,
                explanation: "Framely has Screen Recording turned on, but its signature no longer matches what macOS recorded. This can happen after an update. Removing the old approval lets you approve it again.",
                canRepair: true,
                savedRule: Data("Framely, before the update".utf8),
                currentRule: Data("Framely, after the update".utf8)
            ),
            PermissionRecord(
                id: UUID(),
                service: .accessibility,
                appBundleID: "com.example.notely",
                appName: "Notely",
                appPath: "/Applications/Notely.app",
                status: .notSure,
                explanation: "Notely has Accessibility turned on, but macOS stored no signature to compare it with. If it does not work, turn it off and on in System Settings.",
                canRepair: false
            ),
            PermissionRecord(
                id: UUID(),
                service: .camera,
                appBundleID: "com.example.oldapp",
                appName: "com.example.oldapp",
                appPath: nil,
                status: .appMissing,
                explanation: "macOS has Camera turned on for com.example.oldapp, but the app could not be found on this Mac. It was probably deleted or moved.",
                canRepair: false
            ),
            PermissionRecord(
                id: UUID(),
                service: .microphone,
                appBundleID: "com.example.tilebar",
                appName: "Tilebar",
                appPath: "/Applications/Tilebar.app",
                status: .off,
                explanation: "Tilebar has Microphone turned off. It was either denied or never approved.",
                canRepair: false
            ),
            PermissionRecord(
                id: UUID(),
                service: .allFiles,
                appBundleID: "com.example.papertrail",
                appName: "Papertrail",
                appPath: "/Applications/Papertrail.app",
                status: .working,
                explanation: "Papertrail has Full Disk Access turned on, and its signature matches what macOS recorded. This permission should work.",
                canRepair: false
            )
        ]
    }
}
