import AppKit
import Combine

@MainActor
class AppState: ObservableObject {
    @Published var records: [PermissionRecord] = []
    @Published var isScanning = false
    @Published var scanCount = 0            // goes up by one after every finished scan
    @Published var hasFDA = false
    @Published var scanWarning: String?
    @Published var userListHidden = false
    @Published var selectedRecord: PermissionRecord?
    @Published var repairResult: RepairResult?
    @Published var isRepairing = false
    @Published var isRechecking = false
    @Published var approval = Approval.waiting
    @Published var showFixSheet = false

    // After a reset, has the user approved the app again?
    enum Approval { case waiting, notYet, approved }

    let isDemo: Bool
    // Keeps the scan screen up long enough to be seen. Zero in tests.
    var minimumScanTime: Duration = .zero
    private let dataProvider: DataProvider
    let repairRunner: RepairRunnerProtocol
    private let openURL: (URL) -> Void

    init(demo: Bool = false,
         dataProvider: DataProvider? = nil,
         repairRunner: RepairRunnerProtocol? = nil,
         openURL: @escaping (URL) -> Void = { NSWorkspace.shared.open($0) }) {
        self.isDemo = demo
        self.dataProvider = dataProvider ?? (demo ? DemoDataProvider() : LiveDataProvider())
        self.repairRunner = repairRunner ?? (demo ? DemoRepairRunner() : LiveRepairRunner())
        self.openURL = openURL
    }

    // The welcome screen shows until this is true.
    var canScan: Bool { isDemo || hasFDA }

    func checkFDA() {
        hasFDA = TCCReader.canRead(path: TCCReader.systemDBPath)
    }

    // Called at launch and whenever the user comes back from another app.
    func becameActive() {
        if !isDemo && !hasFDA { checkFDA() }
        if canScan && scanCount == 0 {
            scan()
        } else if showFixSheet && repairResult == .success && approval != .approved && !isDemo {
            Task { await recheckApproval() }
        }
    }

    func scan() {
        guard !isScanning else { return }
        isScanning = true
        let provider = dataProvider
        let shortest = minimumScanTime
        Task { [weak self] in
            async let pause: Void? = try? Task.sleep(for: shortest)
            let loaded = await Task.detached(priority: .userInitiated) { await provider.scan() }.value
            _ = await pause
            guard let self else { return }
            self.show(loaded)
            self.scanCount += 1
            self.isScanning = false
        }
    }

    private func show(_ result: ScanResult) {
        records = result.records
        scanWarning = result.warning
        userListHidden = result.userListHidden
    }

    func openFixSheet(for record: PermissionRecord) {
        selectedRecord = record
        repairResult = nil
        approval = .waiting
        showFixSheet = true
    }

    // If the reset worked but the app is not allowed yet, the list behind the sheet is out of date. Read it again.
    func closeFixSheet() {
        showFixSheet = false
        if repairResult == .success && approval != .approved && !isDemo {
            Task { await recheckApproval() }
        }
    }

    // One reset at a time. The tool runs in the background so the window stays responsive.
    func repair(record: PermissionRecord) async {
        guard !isRepairing else { return }
        isRepairing = true
        let runner = repairRunner
        let result = await Task.detached {
            runner.reset(service: record.service, bundleID: record.appBundleID)
        }.value
        isRepairing = false
        repairResult = result
        if result == .success { openSystemSettings(for: record.service) }
    }

    // Reads the list again without the scan screen, to see if the user approved the app.
    func recheckApproval() async {
        guard !isRechecking, let record = selectedRecord, repairResult == .success else { return }
        isRechecking = true
        let provider = dataProvider
        let loaded = await Task.detached(priority: .userInitiated) { await provider.scan() }.value
        isRechecking = false
        show(loaded)
        let works = loaded.records.contains {
            $0.service == record.service && $0.appBundleID == record.appBundleID && $0.status == .working
        }
        approval = works ? .approved : .notYet
    }

    // Demo only: the switch in the last step can be tried, and changes nothing on the Mac.
    func approveInDemo() {
        guard isDemo, let record = selectedRecord, repairResult == .success else { return }
        records = records
            .map { $0 == record ? DemoDataProvider.approved(record) : $0 }
            .sortedForDisplay()
        approval = .approved
    }

    func scanAgain() {
        showFixSheet = false
        selectedRecord = nil
        repairResult = nil
        scan()
    }

    // Open the System Settings privacy pane for a service.
    // No-ops in demo mode so the demo never opens a real app window.
    func openSystemSettings(for service: TCCService) {
        guard !isDemo, let url = service.settingsURL else { return }
        openURL(url)
    }
}
