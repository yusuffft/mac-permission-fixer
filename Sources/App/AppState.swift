import AppKit
import Combine

@MainActor
class AppState: ObservableObject {
    @Published var records: [PermissionRecord] = []
    @Published var isScanning = false
    @Published var hasFDA = false
    @Published var scanWarning: String?
    @Published var userListHidden = false
    @Published var selectedRecord: PermissionRecord?
    @Published var repairResult: RepairResult?
    @Published var isRepairing = false
    @Published var showFixSheet = false

    let isDemo: Bool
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

    func checkFDA() {
        hasFDA = TCCReader.canRead(path: TCCReader.systemDBPath)
    }

    func scan() {
        guard !isScanning else { return }
        isScanning = true
        scanWarning = nil
        records = []
        let provider = dataProvider
        Task.detached(priority: .userInitiated) { [weak self] in
            let loaded = await provider.scan()
            await MainActor.run { [weak self] in
                guard let self = self else { return }
                self.records = loaded.records
                self.scanWarning = loaded.warning
                self.userListHidden = loaded.userListHidden
                self.isScanning = false
            }
        }
    }

    func openFixSheet(for record: PermissionRecord) {
        selectedRecord = record
        repairResult = nil
        showFixSheet = true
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
        if result == .success, !isDemo, let url = record.service.settingsURL {
            openURL(url)
        }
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
